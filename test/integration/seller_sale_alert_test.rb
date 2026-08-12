require "test_helper"

# When a buyer pays, the seller gets an order_paid alert that links to the order.
class SellerSaleAlertTest < ActionDispatch::IntegrationTest
  test "seller is alerted on sale and alert opens the order" do
    order = orders(:open_checkout)
    seller = order.seller
    listing = order.listing

    assert_equal "open", order.status
    assert_equal "active", listing.status

    assert_difference -> { seller.notifications.where(kind: "order_paid").count }, 1 do
      Orders::MarkPaid.call(order, paypal_capture_id: "CAP-SALE-ALERT-1")
    end

    order.reload
    listing.reload
    assert order.paid?
    assert_equal "sold", listing.status

    note = seller.notifications.where(kind: "order_paid").order(:id).last
    assert_equal "Sold: #{listing.title}", note.title
    assert_match(/paid via PayPal/i, note.body)
    assert_equal order_path(order), note.url
    assert_equal order, note.notifiable
    assert_equal order.buyer, note.actor
    assert_nil note.read_at

    sign_in_as seller

    get notifications_url
    assert_response :success
    assert_match note.title, response.body
    assert_match mark_read_notification_path(note), response.body

    post mark_read_notification_url(note)
    assert_redirected_to order_path(order)
    assert note.reload.read_at.present?

    follow_redirect!
    assert_response :success
    assert_match "Order ##{order.id}", response.body
    assert_match listing.title, response.body
    assert_match "Message buyer", response.body
    assert_match "Paid", response.body
  end

  test "buyer capture flow also creates seller sale alert" do
    order = orders(:open_checkout)
    seller = order.seller
    buyer = order.buyer

    sign_in_as buyer

    assert_difference -> { seller.notifications.where(kind: "order_paid").count }, 1 do
      get capture_order_url(order)
    end

    assert_redirected_to order_url(order)
    order.reload
    assert order.paid?

    note = seller.notifications.where(kind: "order_paid", notifiable: order).sole
    assert_equal order_path(order), note.url

    sign_in_as seller
    post mark_read_notification_url(note)
    assert_redirected_to order_path(order)

    follow_redirect!
    assert_response :success
    assert_match "Order ##{order.id}", response.body
  end
end
