require "test_helper"

class FollowsControllerTest < ActionDispatch::IntegrationTest
  test "create requires auth" do
    post user_follows_url(users(:other_seller))
    assert_redirected_to new_session_url
  end

  test "create follow" do
    sign_in_as users(:buyer)
    assert_difference "Follow.count", 1 do
      post user_follows_url(users(:other_seller))
    end
    assert_response :redirect
    assert Follow.exists?(follower: users(:buyer), followed: users(:other_seller))
  end

  test "create is idempotent when already following" do
    sign_in_as users(:buyer)
    assert_no_difference "Follow.count" do
      post user_follows_url(users(:seller))
    end
    assert_response :redirect
  end

  test "destroy unfollow" do
    sign_in_as users(:buyer)
    follow = follows(:buyer_follows_seller)
    assert_difference "Follow.count", -1 do
      delete follow_url(follow)
    end
    assert_response :redirect
  end

  test "destroy only own follows" do
    sign_in_as users(:seller)
    follow = follows(:buyer_follows_seller)
    delete follow_url(follow)
    assert_response :not_found
    assert Follow.exists?(follow.id)
  end

  test "cannot follow self" do
    sign_in_as users(:seller)
    assert_no_difference "Follow.count" do
      post user_follows_url(users(:seller))
    end
    assert_response :redirect
    assert flash[:alert].present?
  end

  test "cannot follow pure buyer with no sales activity" do
    sign_in_as users(:seller)
    assert_not users(:buyer).followable?
    assert_no_difference "Follow.count" do
      post user_follows_url(users(:buyer))
    end
    assert_response :redirect
    assert_match(/sellers/i, flash[:alert].to_s)
  end
end
