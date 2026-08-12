require "test_helper"

class MyListingsControllerTest < ActionDispatch::IntegrationTest
  test "requires auth" do
    get my_listings_url
    assert_redirected_to new_session_url
  end

  test "shows current user listings with active first" do
    seller = users(:seller)
    sign_in_as seller

    get my_listings_url
    assert_response :success
    assert_match "My listings", response.body
    assert_match listings(:active_wand).title, response.body
    assert_match listings(:sold_item).title, response.body
    assert_match listings(:draft_item).title, response.body

    active_pos = response.body.index(listings(:active_wand).title)
    sold_pos = response.body.index(listings(:sold_item).title)
    draft_pos = response.body.index(listings(:draft_item).title)
    assert active_pos < sold_pos
    assert active_pos < draft_pos
  end

  test "account dropdown links to listings" do
    sign_in_as users(:seller)
    get root_url
    assert_response :success
    assert_select "a[href=?]", my_listings_path, text: "Listings"
  end

  test "profile no longer embeds listings table" do
    sign_in_as users(:seller)
    get profile_url
    assert_response :success
    assert_match "Manage your listings", response.body
    assert_match my_listings_path, response.body
    assert_no_match "Your listings", response.body
  end
end
