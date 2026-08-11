require "test_helper"

class WishlistItemsControllerTest < ActionDispatch::IntegrationTest
  test "index requires auth" do
    get wishlist_items_url
    assert_redirected_to new_session_url
  end

  test "index lists wishlist" do
    sign_in_as users(:buyer)
    get wishlist_items_url
    assert_response :success
    assert_match listings(:expensive_deck).title, response.body
  end

  test "create adds listing" do
    sign_in_as users(:buyer)
    listing = listings(:cheap_silks)
    assert_difference "WishlistItem.count", 1 do
      post listing_wishlist_items_url(listing)
    end
    assert_response :redirect
    assert WishlistItem.exists?(user: users(:buyer), listing: listing)
  end

  test "create is idempotent" do
    sign_in_as users(:buyer)
    listing = listings(:expensive_deck)
    assert_no_difference "WishlistItem.count" do
      post listing_wishlist_items_url(listing)
    end
  end

  test "cannot wishlist own listing" do
    sign_in_as users(:seller)
    assert_no_difference "WishlistItem.count" do
      post listing_wishlist_items_url(listings(:active_wand))
    end
    assert_response :redirect
    assert flash[:alert].present?
  end

  test "destroy removes item" do
    sign_in_as users(:buyer)
    item = wishlist_items(:buyer_wants_deck)
    assert_difference "WishlistItem.count", -1 do
      delete wishlist_item_url(item)
    end
    assert_response :redirect
  end

  test "destroy only own items" do
    sign_in_as users(:seller)
    item = wishlist_items(:buyer_wants_deck)
    delete wishlist_item_url(item)
    assert_response :not_found
    assert WishlistItem.exists?(item.id)
  end
end
