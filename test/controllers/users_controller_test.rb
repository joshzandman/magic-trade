require "test_helper"

class UsersControllerTest < ActionDispatch::IntegrationTest
  test "show is public" do
    get user_url(users(:seller))
    assert_response :success
    assert_match users(:seller).display_name, response.body
    assert_match %r{/seller\z}, user_url(users(:seller))
    assert_select "a[href=?]", sold_path, count: 0
    assert_select "a[href=?]", my_listings_path, count: 0
    assert_match "0 sales", response.body
    assert_match "active listing", response.body
  end

  test "profile listing cards carry a back-to-profile from param" do
    get user_url(users(:seller))
    assert_response :success
    assert_select "a[href=?]", listing_path(listings(:active_wand), from: users(:seller).username)
  end

  test "owner can open sold from their public profile sales count" do
    sign_in_as users(:seller)
    get user_url(users(:seller))
    assert_response :success
    assert_select "a[href=?]", sold_path, text: "0 sales"
    assert_select "a[href=?]", my_listings_path, text: /active listing/
  end

  test "public profile does not show a shipping address" do
    users(:seller).update!(valid_ship_to.merge(ship_to_line1: "999 Secret Ln"))
    get user_url(users(:seller))
    assert_response :success
    assert_no_match "999 Secret Ln", response.body
    assert_no_match "Ship to", response.body
  end

  test "numeric user url redirects to the username" do
    seller = users(:seller)
    get "/users/#{seller.id}"
    assert_redirected_to user_path(seller)
    follow_redirect!
    assert_response :success
    assert_match seller.display_name, response.body
  end

  test "public profile uses display name" do
    users(:seller).update!(public_name: "Wand Wizard")
    get user_url(users(:seller))
    assert_response :success
    assert_match "Wand Wizard", response.body
    assert_no_match "Demo Seller", response.body
  end

  test "profile shows active and sold listings by default" do
    get user_url(users(:seller))
    assert_response :success
    assert_match listings(:active_wand).title, response.body
    assert_match listings(:sold_item).title, response.body
    assert_match "Sold", response.body
  end

  test "filter hide sold shows only active" do
    get user_url(users(:seller), filter: "active")
    assert_response :success
    assert_match listings(:active_wand).title, response.body
    assert_no_match listings(:sold_item).title, response.body
  end

  test "does not show draft or removed listings" do
    removed = listings(:cheap_silks)
    removed.update_column(:status, "removed")
    removed.update_column(:user_id, users(:seller).id)

    get user_url(users(:seller))
    assert_no_match listings(:draft_item).title, response.body
    assert_no_match removed.title, response.body
  end

  test "shows Unfollow when current user already follows the profile" do
    sign_in_as users(:buyer)
    get user_url(users(:seller))
    assert_response :success
    assert_match "Unfollow", response.body
    assert_no_match(/>Follow</, response.body)
  end

  test "shows Follow when current user does not follow the profile" do
    sign_in_as users(:buyer)
    get user_url(users(:other_seller))
    assert_response :success
    assert_match "Follow", response.body
    assert_no_match "Unfollow", response.body
  end

  test "hides follow on pure buyer profile with no sales activity" do
    pure_buyer = users(:buyer)
    assert_not pure_buyer.followable?

    sign_in_as users(:seller)
    get user_url(pure_buyer)
    assert_response :success
    assert_no_match(/\bFollow\b/, response.body)
    assert_no_match "Unfollow", response.body
    assert_no_match "Sign in to follow", response.body
  end

  test "guest does not see follow CTA on non-seller profile" do
    get user_url(users(:buyer))
    assert_response :success
    assert_no_match "Sign in to follow", response.body
  end

  test "public profile shows an Unsplash dark abstract banner" do
    get user_url(users(:seller))
    assert_response :success
    assert_select "img.profile-banner-image"
    assert_no_match "Photo by", response.body
    assert users(:seller).reload.unsplash_banner.present?
  end

  test "custom banner still shows on the public profile" do
    seller = users(:seller)
    seller.banner.attach(
      io: File.open(sample_photo_path, "rb"),
      filename: "banner.jpg",
      content_type: "image/jpeg"
    )

    get user_url(seller)
    assert_response :success
    assert_select "img.profile-banner-image"
  end

  test "banned profile hides listings and follow" do
    seller = users(:seller)
    Users::Ban.call(user: seller, by: users(:admin))

    get user_url(seller)
    assert_response :success
    assert_match "no longer active", response.body
    assert_no_match listings(:active_wand).title, response.body
    assert_no_match listings(:sold_item).title, response.body
    assert_no_match(/\bFollow\b/, response.body)
  end
end
