require "test_helper"

class CheckoutsControllerTest < ActionDispatch::IntegrationTest
  test "cancel returns the buyer to the listing and creates no order" do
    sign_in_as users(:buyer)
    listing = listings(:cheap_silks)

    result = Orders::CreateCheckout.call(listing: listing, buyer: users(:buyer), tos_accepted: true)

    assert_no_difference "Order.count" do
      get cancel_checkout_url(paypal_return: result[:intent].token)
    end

    assert_redirected_to listing_url(listing)
    assert_match(/cancelled/i, flash[:alert])
  end

  test "cancel without a session still restores the buyer and returns to the listing" do
    listing = listings(:cheap_silks)
    result = Orders::CreateCheckout.call(listing: listing, buyer: users(:buyer), tos_accepted: true)

    get cancel_checkout_url(paypal_return: result[:intent].token)
    assert_redirected_to listing_url(listing)
    follow_redirect!
    assert_response :success
    assert_select "button", text: "Sign out"
  end

  test "mock complete records a paid order" do
    sign_in_as users(:buyer)
    listing = listings(:cheap_silks)
    result = Orders::CreateCheckout.call(listing: listing, buyer: users(:buyer), tos_accepted: true)

    assert_difference "Order.count", 1 do
      get complete_checkout_url(paypal_return: result[:intent].token)
    end

    order = Order.order(:id).last
    assert_redirected_to order_url(order)
    assert order.paid?
    assert_equal "sold", listing.reload.status
    assert_equal "123 Oak St", order.ship_to_line1
  end
end
