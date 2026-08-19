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
    assert_no_match "Request review", response.body
  end

  test "seller sees paid sales on sold page" do
    sign_in_as users(:seller)
    get sold_url
    assert_response :success
    assert_match "Sold", response.body
    assert_select "a[href=?]", user_path(users(:seller)), text: "← Back to profile"
    assert_match orders(:paid_sale).listing.title, response.body
    assert_match users(:buyer).display_name, response.body
    assert_match contact_order_path(orders(:paid_sale)), response.body
    assert_match "Message buyer", response.body
    assert_no_match orders(:open_checkout).listing.title, response.body
    assert_select "form[action=?]", request_review_order_path(orders(:paid_sale))
    assert_match "Request review", response.body
    assert_no_match "Request reviews", response.body
  end

  test "sold page hides request review until a sale is four days old" do
    orders(:paid_sale).update!(paid_at: 2.days.ago)
    sign_in_as users(:seller)
    get sold_url
    assert_response :success
    assert_select "form[action=?]", request_review_order_path(orders(:paid_sale)), count: 0
    assert_no_match "Request review", response.body
    assert_no_match "Requested", response.body
  end

  test "seller can request a review from the sold card" do
    sign_in_as users(:seller)
    order = orders(:paid_sale)

    assert_difference -> { order.buyer.notifications.where(kind: "review_request").count }, 1 do
      post request_review_order_url(order)
    end

    assert_redirected_to sold_url
    assert_equal "A request has been sent!", flash[:notice]
    follow_redirect!
    assert_select "form[action=?]", request_review_order_path(order), count: 0
    assert_match "Requested", response.body
  end

  test "buyer cannot request a review" do
    sign_in_as users(:buyer)
    order = orders(:paid_sale)

    assert_no_difference -> { Notification.where(kind: "review_request").count } do
      post request_review_order_url(order)
    end
    assert_redirected_to order_url(order)
    assert_match(/only the seller/i, flash[:alert].to_s)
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
    assert_no_match "Request review", response.body
    assert_no_match "Requested", response.body
  end

  test "order show includes message action for seller" do
    sign_in_as users(:seller)
    order = orders(:paid_sale)
    get order_url(order)
    assert_response :success
    assert_select "a[href=?]", contact_order_path(order), text: "Message buyer"
    assert_select "form[action=?]", request_review_order_path(order)
    assert_match "Request review", response.body
  end

  test "order show shows requested after the seller asks" do
    sign_in_as users(:seller)
    order = orders(:paid_sale)
    post request_review_order_url(order), headers: { "HTTP_REFERER" => order_url(order) }
    assert_redirected_to order_url(order)
    assert_equal "A request has been sent!", flash[:notice]
    follow_redirect!
    assert_select "form[action=?]", request_review_order_path(order), count: 0
    assert_match "Requested", response.body
  end

  test "account dropdown links to purchases and sold" do
    sign_in_as users(:buyer)
    get root_url
    assert_response :success
    assert_select "a[href=?]", user_path(users(:buyer)), text: users(:buyer).display_name
    assert_select "a[href=?]", profile_path, text: "Edit profile"
    assert_select "a[href=?]", purchases_path, text: "Purchases"
    assert_select "a[href=?]", sold_path, text: "Sold"
    assert_select "a[href=?]", sold_path(filter: "to_ship"), count: 0
  end

  test "sold menu item badges unshipped sales and opens the to-ship filter" do
    sign_in_as users(:seller)
    get root_url
    assert_response :success
    assert_select "a[href=?]", sold_path(filter: "to_ship") do
      assert_select "span", text: "Sold"
      assert_select "span", text: "1"
    end

    Orders::MarkShipped.call(orders(:paid_sale), tracking_number: "9400")
    get root_url
    assert_select "a[href=?]", sold_path, text: "Sold"
    assert_select "a[href=?]", sold_path(filter: "to_ship"), count: 0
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

  test "buyer checkout does not persist an open order" do
    sign_in_as users(:buyer)
    assert_no_difference "Order.count" do
      post listing_orders_url(listings(:cheap_silks)), params: {
        tos_accepted: "1",
        buyer_notes: "Meetup",
        ship_to: "US"
      }
    end
    assert_response :redirect
    assert_match %r{/checkout/mock\?paypal_return=}, response.redirect_url
  end

  test "seller sees the buyer shipping address on the order" do
    sign_in_as users(:seller)
    get order_url(orders(:paid_sale))
    assert_response :success
    assert_match "Ship to", response.body
    assert_match "123 Oak St", response.body
    assert_match "Austin", response.body
    assert_select "button[aria-label=?]", "Copy address" do |buttons|
      assert_equal orders(:paid_sale).formatted_mailing_address_text, buttons.first["data-clipboard-text-value"]
    end
    assert_select "button[aria-label=?]", "Copy email", count: 0
  end

  test "order ship to includes copy buttons for address and email" do
    order = orders(:paid_sale)
    order.update!(ship_to_email: "ship@example.com")
    sign_in_as users(:seller)
    get order_url(order)
    assert_response :success
    assert_select "button[aria-label=?]", "Copy address" do |buttons|
      assert_equal order.formatted_mailing_address_text, buttons.first["data-clipboard-text-value"]
    end
    assert_select "button[aria-label=?]", "Copy email" do |buttons|
      assert_equal "ship@example.com", buttons.first["data-clipboard-text-value"]
    end
    assert_match "ship@example.com", response.body
  end

  test "buyer does not see ship-to copy buttons" do
    order = orders(:paid_sale)
    order.update!(ship_to_email: "ship@example.com")
    sign_in_as users(:buyer)
    get order_url(order)
    assert_response :success
    assert_match "123 Oak St", response.body
    assert_match "ship@example.com", response.body
    assert_select "button[aria-label=?]", "Copy address", count: 0
    assert_select "button[aria-label=?]", "Copy email", count: 0
  end

  test "seller and buyer can copy the tracking number" do
    order = orders(:paid_sale)
    Orders::MarkShipped.call(order, tracking_number: "9400111899223")

    [ users(:seller), users(:buyer) ].each do |viewer|
      sign_in_as viewer
      get order_url(order)
      assert_response :success, "expected #{viewer.email_address} to see the order"
      assert_select "button[aria-label=?]", "Copy tracking number" do |buttons|
        assert_equal "9400111899223", buttons.first["data-clipboard-text-value"]
      end
    end
  end

  test "buyer checkout always uses the flat shipping fee" do
    listing = listings(:cheap_silks)
    listing.update!(shipping_dollars: "5.00")
    sign_in_as users(:buyer)
    assert_no_difference "Order.count" do
      post listing_orders_url(listing), params: { tos_accepted: "1", ship_to: "CA" }, headers: geo_headers("US")
    end
    assert_response :redirect
    intent = Orders::CreateCheckout.call(
      listing: listing.reload,
      buyer: users(:buyer),
      tos_accepted: true,
      country_code: "US"
    )[:intent]
    assert_equal 500, intent.shipping_cents
  end

  test "buyer outside the United States cannot start checkout" do
    sign_in_as users(:buyer)
    listing = listings(:cheap_silks)

    %w[GB CA AU].each do |country|
      assert_no_difference "Order.count" do
        post listing_orders_url(listing), params: { tos_accepted: "1" }, headers: geo_headers(country)
      end
      assert_redirected_to listing_url(listing), "expected #{country} checkout to be blocked"
      assert_match(/United States/, flash[:alert])
    end
  end

  test "show rejects non participants" do
    sign_in_as users(:other_seller)
    get order_url(orders(:open_checkout))
    assert_redirected_to root_url
  end

  test "buyer can view own paid order" do
    sign_in_as users(:buyer)
    get order_url(orders(:paid_sale))
    assert_response :success
  end

  test "open order show sends the buyer back to the listing and deletes the row" do
    sign_in_as users(:buyer)
    order = orders(:open_checkout)
    listing = order.listing

    assert_difference "Order.count", -1 do
      get order_url(order)
    end
    assert_redirected_to listing_url(listing)
    assert_match(/cancelled/i, flash[:alert])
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
    listing = order.listing

    get order_url(order, paypal_return: token)
    assert_redirected_to listing_url(listing)
    follow_redirect!
    assert_response :success
    assert_select "button", text: "Sign out"
    assert_match listing.title, response.body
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
