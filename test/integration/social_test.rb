require "test_helper"

class SocialTest < ActionDispatch::IntegrationTest
  test "follow and unfollow" do
    sign_in_as users(:buyer)
    seller = users(:other_seller)

    assert_difference "Follow.count", 1 do
      post user_follows_url(seller)
    end
    assert_response :redirect

    follow = Follow.find_by!(follower: users(:buyer), followed: seller)
    assert_difference "Follow.count", -1 do
      delete follow_url(follow)
    end
  end

  test "wishlist add and remove" do
    sign_in_as users(:buyer)
    listing = listings(:cheap_silks)

    assert_difference "WishlistItem.count", 1 do
      post listing_wishlist_items_url(listing)
    end

    item = WishlistItem.find_by!(user: users(:buyer), listing: listing)
    assert_difference "WishlistItem.count", -1 do
      delete wishlist_item_url(item)
    end
  end

  test "wishlist page requires auth" do
    get wishlist_items_url
    assert_redirected_to new_session_url
  end
end
