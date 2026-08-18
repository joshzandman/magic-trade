require "test_helper"

class Admin::LiveControllerTest < ActionDispatch::IntegrationTest
  test "requires admin" do
    sign_in_as users(:seller)
    get admin_live_url
    assert_redirected_to root_url
  end

  test "admin sees the live feed and on-site count" do
    event = LiveEvent.record!(
      kind: "sale",
      title: "Used ebony wand sold",
      body: "$40.00",
      url: order_path(orders(:paid_sale)),
      actor: users(:buyer)
    )
    Presence.heartbeat!(user: users(:buyer), path: "/", country_code: "US")
    Presence.heartbeat!(user: users(:buyer), path: "/listings", country_code: "US")
    Presence.heartbeat!(user: users(:buyer), path: "/how-it-works", country_code: "US")
    Presence.heartbeat!(guest_token: "guest-1", path: "/how-it-works", country_code: "CA")
    Presence.heartbeat!(guest_token: "guest-2", path: "/")

    sign_in_as users(:admin)
    get admin_live_url
    assert_response :success
    assert_match "On site now", response.body
    assert_match users(:buyer).display_name, response.body
    assert_match "United States", response.body
    assert_match "How it works", response.body
    assert_no_match "Home →", response.body
    assert_match "Guest", response.body
    assert_match "Canada", response.body
    assert_match "How it works", response.body
    assert_match "Member", response.body
    assert_match "Guests", response.body
    assert_select "#admin_live_presence" do
      assert_select "p", text: "3"
      assert_select "p", text: "Visits today"
    end
    assert_match event.title, response.body
    assert_match "Sold", response.body
    assert_select "a[href=?]", user_path(users(:buyer)), text: users(:buyer).display_name
  end

  test "activity names link to the member profile" do
    seller = users(:seller)
    LiveEvent.record!(
      kind: "listing",
      title: "#{seller.display_name} listed “Used ebony wand”",
      url: listing_path(listings(:active_wand)),
      actor: seller
    )

    sign_in_as users(:admin)
    get admin_live_url
    assert_response :success
    assert_select "a[href=?]", user_path(seller), text: seller.display_name
    assert_select "a[href=?]", listing_path(listings(:active_wand)), text: "listed “Used ebony wand”"
  end

  test "activity feed shows at most 20 events and is scrollable" do
    21.times do |i|
      LiveEvent.record!(kind: "signup", title: "Signup #{i}")
    end

    sign_in_as users(:admin)
    get admin_live_url
    assert_response :success
    assert_no_match "Signup 0", response.body
    assert_match "Signup 20", response.body
    assert_select "#admin_live_events > div", count: 20
    assert_select "#admin_live_events.admin-live-events"
  end
end
