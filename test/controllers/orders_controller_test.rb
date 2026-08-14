require "test_helper"

class OrdersControllerTest < ActionDispatch::IntegrationTest
  test "create requires auth" do
    post listing_orders_url(listings(:cheap_silks)), params: { tos_accepted: "1" }
    assert_redirected_to new_session_url
  end

  test "purchases requires auth" do
    get purchases_url
    assert_redirected_to new_session_url
  end

  test "sold requires auth" do
    get sold_url
    assert_redirected_to new_session_url
  end

  test "buyer sees their purchases" do
    sign_in_as users(:buyer)
    get purchases_url
    assert_response :success
    assert_match "Purchases", response.body
    assert_match orders(:paid_sale).listing.title, response.body
    assert_match contact_order_path(orders(:paid_sale)), response.body
    assert_match "Message seller", response.body
    assert_no_match orders(:open_checkout).listing.title, response.body
  end

  test "seller sees paid sales on sold page" do
    sign_in_as users(:seller)
    get sold_url
    assert_response :success
    assert_match "Sold", response.body
    assert_match orders(:paid_sale).listing.title, response.body
    assert_match users(:buyer).display_name, response.body
    assert_match contact_order_path(orders(:paid_sale)), response.body
    assert_match "Message buyer", response.body
    assert_no_match orders(:open_checkout).listing.title, response.body
  end

  test "refunded orders stay on purchases and sold" do
    order = orders(:paid_sale)
    Orders::MarkRefunded.call(order)

    sign_in_as users(:buyer)
    get purchases_url
    assert_response :success
    assert_match order.listing.title, response.body
    assert_match "Refunded", response.body

    sign_in_as users(:seller)
    get sold_url
    assert_response :success
    assert_match order.listing.title, response.body
    assert_match "Refunded", response.body
  end

  test "order show includes message action for buyer" do
    sign_in_as users(:buyer)
    order = orders(:paid_sale)
    get order_url(order)
    assert_response :success
    assert_select "a[href=?]", contact_order_path(order), text: "Message seller"
  end

  test "order show includes message action for seller" do
    sign_in_as users(:seller)
    order = orders(:paid_sale)
    get order_url(order)
    assert_response :success
    assert_select "a[href=?]", contact_order_path(order), text: "Message buyer"
  end

  test "account dropdown links to purchases and sold" do
    sign_in_as users(:buyer)
    get root_url
    assert_response :success
    assert_select "a[href=?]", purchases_path, text: "Purchases"
    assert_select "a[href=?]", sold_path, text: "Sold"
  end

  test "contact opens conversation for order participants" do
    sign_in_as users(:seller)
    order = orders(:paid_sale)

    assert_difference "Conversation.count", 1 do
      get contact_order_url(order)
    end
    conversation = Conversation.order(:id).last
    assert_equal order.listing, conversation.listing
    assert_equal order.buyer, conversation.buyer
    assert_equal order.seller, conversation.seller
    assert_redirected_to conversation_url(conversation)
  end

  test "buyer creates open order" do
    sign_in_as users(:buyer)
    assert_difference "Order.count", 1 do
      post listing_orders_url(listings(:cheap_silks)), params: {
        tos_accepted: "1",
        buyer_notes: "Meetup",
        ship_to: "US"
      }
    end
    order = Order.order(:id).last
    assert order.open?
    assert_equal "US", order.ship_to_country
    assert_response :redirect
  end

  test "buyer checkout ignores a ship-to that does not match their country" do
    listing = listings(:cheap_silks)
    listing.update!(shipping_us_cents: 500, shipping_ca_cents: 1800)
    sign_in_as users(:buyer)
    post listing_orders_url(listing), params: { tos_accepted: "1", ship_to: "CA" }, headers: geo_headers("US")
    order = Order.order(:id).last
    assert_equal 500, order.shipping_cents
    assert_equal "US", order.ship_to_country
  end

  test "buyer with a Canada profile is charged the Canada fee" do
    listing = listings(:cheap_silks)
    listing.update!(shipping_us_cents: 500, shipping_ca_cents: 1800)
    users(:buyer).update!(country_code: "CA")
    sign_in_as users(:buyer)
    post listing_orders_url(listing), params: { tos_accepted: "1", ship_to: "US" }, headers: geo_headers("US")
    order = Order.order(:id).last
    assert_equal 1800, order.shipping_cents
    assert_equal "CA", order.ship_to_country
  end

  test "buyer outside the US and Canada cannot start checkout" do
    sign_in_as users(:buyer)
    listing = listings(:cheap_silks)
    assert_no_difference "Order.count" do
      post listing_orders_url(listing), params: { tos_accepted: "1" }, headers: geo_headers("GB")
    end
    assert_redirected_to listing_url(listing)
    assert_match(/United States and Canada/, flash[:alert])
  end

  test "show rejects non participants" do
    sign_in_as users(:other_seller)
    get order_url(orders(:open_checkout))
    assert_redirected_to root_url
  end

  test "buyer can view own order" do
    sign_in_as users(:buyer)
    get order_url(orders(:open_checkout))
    assert_response :success
  end

  test "seller can view their sale order" do
    sign_in_as users(:seller)
    get order_url(orders(:paid_sale))
    assert_response :success
  end

  test "seller can mark a paid order shipped" do
    sign_in_as users(:seller)
    order = orders(:paid_sale)

    post ship_order_url(order), params: { tracking_number: "1Z999AA10123456784" }
    assert_redirected_to order_url(order)
    assert order.reload.shipped?
    assert_equal "1Z999AA10123456784", order.tracking_number

    follow_redirect!
    assert_match "Shipped", response.body
    assert_match "1Z999AA10123456784", response.body
  end

  test "buyer cannot mark shipped" do
    sign_in_as users(:buyer)
    order = orders(:paid_sale)

    post ship_order_url(order), params: { tracking_number: "NOPE" }
    assert_redirected_to order_url(order)
    assert_not order.reload.shipped?
  end

  test "seller sees mark shipped form on paid order" do
    sign_in_as users(:seller)
    get order_url(orders(:paid_sale))
    assert_response :success
    assert_select "form[action=?]", ship_order_path(orders(:paid_sale))
    assert_match "Mark shipped", response.body
  end

  test "existing tracking shows a disabled update tracking button" do
    sign_in_as users(:seller)
    order = orders(:paid_sale)
    order.update!(shipped_at: 1.day.ago, tracking_number: "9400111222333")

    get order_url(order)
    assert_response :success
    assert_match "Update tracking", response.body
    assert_select "input[type=submit][disabled][value=?]", "Update tracking"
    assert_no_match "Mark shipped", response.body
  end

  test "seller can mark a paid order refunded" do
    sign_in_as users(:seller)
    order = orders(:paid_sale)

    post refund_order_url(order)
    assert_redirected_to order_url(order)
    assert order.reload.refunded?

    follow_redirect!
    assert_match "Refunded", response.body
    assert_select "form[action=?]", ship_order_path(order), count: 0
    assert_no_match "Not shipped yet", response.body
    assert_no_match "Mark shipped", response.body
  end

  test "buyer cannot mark refunded" do
    sign_in_as users(:buyer)
    order = orders(:paid_sale)

    post refund_order_url(order)
    assert_redirected_to order_url(order)
    assert order.reload.paid?
  end

  test "refunded order show hides shipping box" do
    order = orders(:paid_sale)
    Orders::MarkRefunded.call(order)

    sign_in_as users(:seller)
    get order_url(order)
    assert_response :success
    assert_select "span", text: "Refunded"
    assert_select "form[action=?]", ship_order_path(order), count: 0
    assert_no_match "Payment recorded", response.body
    assert_no_match "Not shipped yet", response.body
    assert_select "form[action=?]", relist_order_path(order)
    assert_select "button.btn-danger", count: 0
  end

  test "seller can relist after refund" do
    sign_in_as users(:seller)
    order = orders(:paid_sale)
    listing = order.listing
    listing.photos.attach(
      io: File.open(sample_photo_path, "rb"),
      filename: "sample.jpg",
      content_type: "image/jpeg"
    ) unless listing.photos.attached?
    Orders::MarkRefunded.call(order)

    post relist_order_url(order)
    assert_redirected_to listing_url(listing)
    assert listing.reload.active?
  end

  test "buyer cannot relist" do
    order = orders(:paid_sale)
    Orders::MarkRefunded.call(order)
    sign_in_as users(:buyer)

    post relist_order_url(order)
    assert_redirected_to order_url(order)
    assert order.listing.reload.sold?
  end

  test "paid order show uses danger style for refund button" do
    sign_in_as users(:seller)
    get order_url(orders(:paid_sale))
    assert_response :success
    assert_select "button.btn-danger", text: "Mark as refunded"
  end

  test "capture marks paid" do
    sign_in_as users(:buyer)
    order = orders(:open_checkout)
    get capture_order_url(order)
    assert_redirected_to order_url(order)
    assert order.reload.paid?
  end

  test "paypal return token restores buyer session on capture without cookie" do
    order = orders(:open_checkout)
    token = order.paypal_return_token

    assert_difference "Session.count", 1 do
      get capture_order_url(order, paypal_return: token)
    end

    assert_redirected_to order_url(order)
    assert order.reload.paid?
    follow_redirect!
    assert_response :success
    assert_select "button", text: "Sign out"
  end

  test "paypal return token restores buyer session on cancel without cookie" do
    order = orders(:open_checkout)
    token = order.paypal_return_token

    get order_url(order, paypal_return: token)
    assert_response :success
    assert_select "button", text: "Sign out"
    assert_match order.listing.title, response.body
  end

  test "invalid paypal return token does not authenticate" do
    order = orders(:open_checkout)
    get capture_order_url(order, paypal_return: "not-a-valid-token")
    assert_redirected_to new_session_url
    assert order.reload.open?
  end

  test "paypal return token for a different order does not authenticate" do
    order = orders(:open_checkout)
    other_token = orders(:paid_sale).paypal_return_token

    get order_url(order, paypal_return: other_token)
    assert_redirected_to new_session_url
  end
end
