require "test_helper"

class CheckoutTest < ActionDispatch::IntegrationTest
  test "buyer can start checkout" do
    sign_in_as users(:buyer)
    listing = listings(:cheap_silks)

    assert_difference "Order.count", 1 do
      post listing_orders_url(listing), params: {
        tos_accepted: "1",
        buyer_notes: "Meetup downtown"
      }
    end

    order = Order.order(:id).last
    assert order.open?
    assert_response :redirect
    assert_match %r{/orders/#{order.id}/mock_paypal}, response.redirect_url
  end

  test "mock capture marks paid" do
    sign_in_as users(:buyer)
    order = orders(:open_checkout)

    get capture_order_url(order)
    assert_redirected_to order_url(order)

    order.reload
    assert order.paid?
    assert_equal "sold", order.listing.reload.status
  end
end
