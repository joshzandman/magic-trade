require "test_helper"

class ListingFlagsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @listing = listings(:active_wand)
  end

  test "create requires authentication" do
    post listing_flags_url(@listing), params: {
      listing_flag: { note: "Spam" }
    }
    assert_redirected_to new_session_url
  end

  test "buyer can flag a listing and admins get alerts" do
    sign_in_as users(:buyer)
    admin = users(:admin)

    assert_difference [ "ListingFlag.count", -> { admin.notifications.where(kind: "listing_flagged").count } ], 1 do
      post listing_flags_url(@listing), params: {
        listing_flag: { note: "Looks like a scam listing" }
      }
    end

    assert_redirected_to listing_url(@listing)
    follow_redirect!
    assert_match(/admins have been notified/i, flash[:notice].to_s + response.body)

    flag = ListingFlag.order(:id).last
    assert_equal users(:buyer), flag.user
    assert_equal @listing, flag.listing
    assert_equal "Looks like a scam listing", flag.note
  end

  test "cannot flag own listing" do
    sign_in_as users(:seller)

    assert_no_difference "ListingFlag.count" do
      post listing_flags_url(@listing), params: {
        listing_flag: { note: "My own listing" }
      }
    end
    assert_redirected_to listing_url(@listing)
  end

  test "cannot flag the same listing twice" do
    sign_in_as users(:buyer)
    ListingFlag.create!(listing: @listing, user: users(:buyer), note: "First flag")

    assert_no_difference "ListingFlag.count" do
      post listing_flags_url(@listing), params: {
        listing_flag: { note: "Second flag" }
      }
    end
    assert_redirected_to listing_url(@listing)
    follow_redirect!
    assert_match(/already been flagged|Couldn/i, flash[:alert].to_s + response.body)
  end

  test "show page includes flag form for signed-in non-owners" do
    sign_in_as users(:buyer)
    get listing_url(@listing)
    assert_response :success
    assert_match "Flag this listing", response.body
    assert_select "form[action=?]", listing_flags_path(@listing)
    assert_select "textarea[name='listing_flag[note]']"
  end

  test "show page does not include flag form for owner" do
    sign_in_as users(:seller)
    get listing_url(@listing)
    assert_response :success
    assert_no_match "Flag this listing", response.body
  end
end
