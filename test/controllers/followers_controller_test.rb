require "test_helper"

class FollowersControllerTest < ActionDispatch::IntegrationTest
  test "index requires auth" do
    get user_followers_url(users(:seller))
    assert_redirected_to new_session_url
  end

  test "owner can see who follows them" do
    sign_in_as users(:seller)
    get user_followers_url(users(:seller))
    assert_response :success
    assert_match users(:buyer).display_name, response.body
    assert_select "a[href=?]", user_path(users(:buyer))
  end

  test "owner with no followers sees an empty state" do
    sign_in_as users(:other_seller)
    get user_followers_url(users(:other_seller))
    assert_response :success
    assert_match "No followers yet", response.body
  end

  test "another member cannot open the followers list" do
    sign_in_as users(:buyer)
    get user_followers_url(users(:seller))
    assert_redirected_to user_path(users(:seller))
    assert_match(/only you/i, flash[:alert].to_s)
  end

  test "owner sees a followers link on their public profile" do
    sign_in_as users(:seller)
    get user_url(users(:seller))
    assert_response :success
    assert_select "a[href=?]", user_followers_path(users(:seller)), text: "1 follower"
  end

  test "visitors see the follower count but not a link" do
    get user_url(users(:seller))
    assert_response :success
    assert_match "1 follower", response.body
    assert_select "a[href=?]", user_followers_path(users(:seller)), count: 0
  end

  test "another member sees the follower count but not a link" do
    sign_in_as users(:buyer)
    get user_url(users(:seller))
    assert_response :success
    assert_match "1 follower", response.body
    assert_select "a[href=?]", user_followers_path(users(:seller)), count: 0
  end
end
