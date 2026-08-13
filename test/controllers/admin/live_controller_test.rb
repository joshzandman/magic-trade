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
    Presence.heartbeat!(users(:buyer), path: "/listings")

    sign_in_as users(:admin)
    get admin_live_url
    assert_response :success
    assert_match "On site now", response.body
    assert_match users(:buyer).display_name, response.body
    assert_match event.title, response.body
    assert_match "Sold", response.body
  end
end
