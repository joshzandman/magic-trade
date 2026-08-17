require "test_helper"

class Webhooks::PaypalControllerTest < ActionDispatch::IntegrationTest
  test "rejects invalid json" do
    post webhooks_paypal_url, params: "not-json", headers: { "CONTENT_TYPE" => "application/json" }
    assert_response :bad_request
  end

  test "accepts capture completed and marks order paid" do
    order = orders(:open_checkout)
    payload = {
      event_type: "PAYMENT.CAPTURE.COMPLETED",
      resource: {
        id: "CAPTURE-WEBHOOK-1",
        status: "COMPLETED",
        supplementary_data: {
          related_ids: { order_id: order.paypal_order_id }
        }
      }
    }

    post webhooks_paypal_url,
         params: payload.to_json,
         headers: { "CONTENT_TYPE" => "application/json" }

    assert_response :ok
    assert order.reload.paid?
    assert_equal "CAPTURE-WEBHOOK-1", order.paypal_capture_id
    assert_equal "sold", order.listing.reload.status
  end

  test "is idempotent for already paid orders" do
    order = orders(:paid_sale)
    payload = {
      event_type: "PAYMENT.CAPTURE.COMPLETED",
      resource: {
        id: order.paypal_capture_id,
        status: "COMPLETED",
        supplementary_data: {
          related_ids: { order_id: order.paypal_order_id }
        }
      }
    }

    assert_no_difference -> { order.seller.reload.completed_sales_count } do
      post webhooks_paypal_url,
           params: payload.to_json,
           headers: { "CONTENT_TYPE" => "application/json" }
    end
    assert_response :ok
  end

  test "unknown order still returns ok" do
    payload = {
      event_type: "PAYMENT.CAPTURE.COMPLETED",
      resource: {
        id: "CAPTURE-UNKNOWN",
        status: "COMPLETED",
        supplementary_data: {
          related_ids: { order_id: "DOES-NOT-EXIST" }
        }
      }
    }

    post webhooks_paypal_url,
         params: payload.to_json,
         headers: { "CONTENT_TYPE" => "application/json" }
    assert_response :ok
  end

  test "refunded event marks paid order refunded" do
    order = orders(:paid_sale)
    payload = {
      event_type: "PAYMENT.CAPTURE.REFUNDED",
      resource: {
        id: "REFUND-1",
        status: "COMPLETED",
        supplementary_data: {
          related_ids: { order_id: order.paypal_order_id }
        }
      }
    }

    post webhooks_paypal_url,
         params: payload.to_json,
         headers: { "CONTENT_TYPE" => "application/json" }

    assert_response :ok
    assert order.reload.refunded?
  end

  test "refunded event matches magicshire invoice id" do
    order = orders(:paid_sale)
    payload = {
      event_type: "PAYMENT.SALE.REFUNDED",
      resource: {
        id: "REFUND-INVOICE",
        status: "COMPLETED",
        invoice_id: order.id.to_s
      }
    }

    post webhooks_paypal_url,
         params: payload.to_json,
         headers: { "CONTENT_TYPE" => "application/json" }

    assert_response :ok
    assert order.reload.refunded?
  end

  test "refunded event matches capture id from up link" do
    order = orders(:paid_sale)
    payload = {
      event_type: "PAYMENT.CAPTURE.REFUNDED",
      resource: {
        id: "REFUND-2",
        status: "COMPLETED",
        links: [
          { "rel" => "up", "href" => "https://api.paypal.com/v2/payments/captures/#{order.paypal_capture_id}" }
        ]
      }
    }

    post webhooks_paypal_url,
         params: payload.to_json,
         headers: { "CONTENT_TYPE" => "application/json" }

    assert_response :ok
    assert order.reload.refunded?
  end

  test "refunded event is idempotent" do
    order = orders(:paid_sale)
    Orders::MarkRefunded.call(order)

    payload = {
      event_type: "PAYMENT.CAPTURE.REFUNDED",
      resource: {
        id: "REFUND-3",
        supplementary_data: { related_ids: { order_id: order.paypal_order_id } }
      }
    }

    post webhooks_paypal_url,
         params: payload.to_json,
         headers: { "CONTENT_TYPE" => "application/json" }
    assert_response :ok
    assert order.reload.refunded?
  end

  test "capture completed creates a paid order from checkout custom_id" do
    listing = listings(:cheap_silks)
    buyer = users(:buyer)
    paypal_order_id = "PAYPAL-INTENT-#{SecureRandom.hex(4)}"

    payload = {
      event_type: "PAYMENT.CAPTURE.COMPLETED",
      resource: {
        id: "CAPTURE-FROM-INTENT",
        status: "COMPLETED",
        custom_id: "#{listing.id}:#{buyer.id}:0",
        supplementary_data: {
          related_ids: { order_id: paypal_order_id }
        }
      }
    }

    assert_difference "Order.count", 1 do
      post webhooks_paypal_url,
           params: payload.to_json,
           headers: { "CONTENT_TYPE" => "application/json" }
    end

    assert_response :ok
    order = Order.find_by!(paypal_order_id: paypal_order_id)
    assert order.paid?
    assert_equal "CAPTURE-FROM-INTENT", order.paypal_capture_id
    assert_equal "sold", listing.reload.status
  end

  test "denied events return ok without changing order" do
    order = orders(:open_checkout)
    payload = {
      event_type: "PAYMENT.CAPTURE.DENIED",
      resource: { id: "CAP-DENIED" }
    }

    post webhooks_paypal_url,
         params: payload.to_json,
         headers: { "CONTENT_TYPE" => "application/json" }
    assert_response :ok
    assert order.reload.open?
  end
end
