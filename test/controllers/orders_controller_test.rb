require "test_helper"

class OrdersControllerTest < ActionDispatch::IntegrationTest
  test "create requires auth" do
    post listing_orders_url(listings(:cheap_silks)), params: { tos_accepted: "1" }
    assert_redirected_to new_session_url
  end

  test "buyer creates open order" do
    sign_in_as users(:buyer)
    assert_difference "Order.count", 1 do
      post listing_orders_url(listings(:cheap_silks)), params: {
        tos_accepted: "1",
        buyer_notes: "Meetup"
      }
    end
    order = Order.order(:id).last
    assert order.open?
    assert_response :redirect
  end

  test "show requires buyer" do
    sign_in_as users(:seller)
    get order_url(orders(:open_checkout))
    assert_redirected_to root_url
  end

  test "buyer can view own order" do
    sign_in_as users(:buyer)
    get order_url(orders(:open_checkout))
    assert_response :success
  end

  test "capture marks paid" do
    sign_in_as users(:buyer)
    order = orders(:open_checkout)
    get capture_order_url(order)
    assert_redirected_to order_url(order)
    assert order.reload.paid?
  end
end
