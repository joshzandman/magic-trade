require "test_helper"

class OrdersControllerTest < ActionDispatch::IntegrationTest
  test "create requires auth" do
    post listing_orders_url(listings(:cheap_silks)), params: { tos_accepted: "1" }
    assert_redirected_to new_session_url
  end

  test "index requires auth" do
    get orders_url
    assert_redirected_to new_session_url
  end

  test "buyer sees only their orders on index" do
    sign_in_as users(:buyer)
    get orders_url
    assert_response :success
    assert_match "My orders", response.body
    assert_match orders(:open_checkout).listing.title, response.body
    assert_match orders(:paid_sale).listing.title, response.body
    assert_match order_path(orders(:open_checkout)), response.body
    assert_match new_listing_conversation_path(orders(:paid_sale).listing), response.body
    assert_match "Message seller", response.body
  end

  test "order show includes message seller for buyer" do
    sign_in_as users(:buyer)
    order = orders(:paid_sale)
    get order_url(order)
    assert_response :success
    assert_select "a[href=?]", new_listing_conversation_path(order.listing), text: "Message seller"
  end

  test "account dropdown links to orders" do
    sign_in_as users(:buyer)
    get root_url
    assert_response :success
    assert_select "a[href=?]", orders_path, text: "Orders"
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

