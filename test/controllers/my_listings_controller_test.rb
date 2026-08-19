require "test_helper"

class MyListingsControllerTest < ActionDispatch::IntegrationTest
  test "requires auth" do
    get my_listings_url
    assert_redirected_to new_session_url
  end

  test "defaults to live listings" do
    seller = users(:seller)
    sign_in_as seller

    get my_listings_url
    assert_response :success
    assert_match "Listings", response.body
    assert_select "a[href=?]", user_path(seller), text: "← Back to profile"
    assert_match listings(:active_wand).title, response.body
    assert_no_match listings(:sold_item).title, response.body
    assert_no_match listings(:draft_item).title, response.body
  end

  test "pending filter shows listings awaiting approval" do
    listing = listings(:draft_item)
    listing.update!(status: "pending")
    sign_in_as users(:seller)

    get my_listings_url(filter: "pending")
    assert_response :success
    assert_match listing.title, response.body
    assert_no_match listings(:active_wand).title, response.body
    assert_select "a.my-listings-tab.is-active", text: /Pending approval/
  end

  test "sold filter shows sold listings" do
    sign_in_as users(:seller)
    get my_listings_url(filter: "sold")
    assert_response :success
    assert_match listings(:sold_item).title, response.body
    assert_no_match listings(:active_wand).title, response.body
  end

  test "drafts filter shows drafts" do
    sign_in_as users(:seller)
    get my_listings_url(filter: "drafts")
    assert_response :success
    assert_match listings(:draft_item).title, response.body
  end

  test "search filters by title" do
    sign_in_as users(:seller)
    get my_listings_url(filter: "live", q: "wand")
    assert_response :success
    assert_match listings(:active_wand).title, response.body
    assert_no_match listings(:sold_item).title, response.body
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
