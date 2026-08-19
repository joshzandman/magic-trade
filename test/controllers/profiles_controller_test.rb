require "test_helper"

class ProfilesControllerTest < ActionDispatch::IntegrationTest
  test "show requires auth" do
    get profile_url
    assert_redirected_to new_session_url
  end

  test "show page" do
    sign_in_as users(:seller)
    get profile_url
    assert_response :success
    assert_match "PayPal email", response.body
    # Account dropdown header links here as "Edit profile"
    assert_match "Edit profile", response.body
    assert_match profile_path, response.body
    assert_select "table.data-table", count: 0
    assert_select ".profile-page"
    assert_select ".profile-avatar"
    %w[Save\ display\ name Save\ username Save\ name Save\ email Save\ PayPal\ email].each do |label|
      assert_select "input[type=submit][value=?][disabled]", label
    end
    assert_select "img.profile-banner-image"
    assert_match "Upload photo", response.body
    assert_match "New background", response.body
    assert_select "a[href=?]", user_followers_path(users(:seller)), text: "1 follower"
    assert_select "a[href=?]", sold_path, text: "0 completed sales"
  end

  test "upload a custom banner stays a preview until confirmed" do
    sign_in_as users(:seller)
    patch profile_url, params: { user: { banner: sample_photo_upload } }
    assert_redirected_to profile_url
    assert_not users(:seller).reload.custom_banner?
    follow_redirect!
    assert_match "Use image", response.body
    assert_match "Cancel", response.body
    assert_match "Preview only", response.body
    assert_no_match "New background", response.body

    patch profile_url, params: { user: { confirm_banner: "1" } }
    assert_redirected_to profile_url
    assert users(:seller).reload.custom_banner?
    follow_redirect!
    assert_match "Use a background instead", response.body
    assert_no_match "Use image", response.body
  end

  test "cancel discards a banner upload preview" do
    sign_in_as users(:seller)
    patch profile_url, params: { user: { banner: sample_photo_upload } }
    patch profile_url, params: { user: { cancel_banner: "1" } }
    assert_redirected_to profile_url
    assert_not users(:seller).reload.custom_banner?
    follow_redirect!
    assert_no_match "Use image", response.body
    assert_match "New background", response.body
  end

  test "cancel deletes the unused upload from storage" do
    sign_in_as users(:seller)
    assert_difference -> { ActiveStorage::Blob.count }, 1 do
      patch profile_url, params: { user: { banner: sample_photo_upload } }
    end
    blob_id = ActiveStorage::Blob.order(:id).last.id

    assert_difference -> { ActiveStorage::Blob.count }, -1 do
      patch profile_url, params: { user: { cancel_banner: "1" } }
    end
    assert_not ActiveStorage::Blob.exists?(blob_id)
  end

  test "remove a custom banner" do
    seller = users(:seller)
    seller.banner.attach(
      io: File.open(sample_photo_path, "rb"),
      filename: "banner.jpg",
      content_type: "image/jpeg"
    )
    blob_id = seller.banner.blob.id
    sign_in_as seller

    patch profile_url, params: { user: { remove_banner: "1" } }
    assert_redirected_to profile_url
    assert_not seller.reload.custom_banner?
    assert seller.unsplash_banner.present?
    assert_not ActiveStorage::Blob.exists?(blob_id)
  end

  test "confirming a new upload deletes the previous custom banner from storage" do
    seller = users(:seller)
    seller.banner.attach(
      io: File.open(sample_photo_path, "rb"),
      filename: "old-banner.jpg",
      content_type: "image/jpeg"
    )
    old_blob_id = seller.banner.blob.id
    sign_in_as seller

    patch profile_url, params: { user: { banner: sample_photo_upload } }
    patch profile_url, params: { user: { confirm_banner: "1" } }
    assert seller.reload.custom_banner?
    assert_not_equal old_blob_id, seller.banner.blob.id
    assert_not ActiveStorage::Blob.exists?(old_blob_id)
  end

  test "confirming an Unsplash preview deletes the previous custom banner" do
    seller = users(:seller)
    seller.banner.attach(
      io: File.open(sample_photo_path, "rb"),
      filename: "banner.jpg",
      content_type: "image/jpeg"
    )
    blob_id = seller.banner.blob.id
    sign_in_as seller

    patch profile_url, params: { user: { refresh_banner: "1" } }
    patch profile_url, params: { user: { confirm_banner: "1" } }
    assert_not seller.reload.custom_banner?
    assert_not ActiveStorage::Blob.exists?(blob_id)
  end

  test "refresh previews a new Unsplash background until confirmed" do
    sign_in_as users(:seller)
    original = Unsplash::RandomSunset::FALLBACKS.first
    users(:seller).update!(unsplash_banner: original)

    patch profile_url, params: { user: { refresh_banner: "1" } }
    assert_redirected_to profile_url
    assert_equal original["id"], users(:seller).reload.unsplash_banner["id"]
    follow_redirect!
    assert_match "Use image", response.body
    assert_match "Cancel", response.body
    assert_select "[data-controller=banner-cooldown]", count: 0

    patch profile_url, params: { user: { confirm_banner: "1" } }
    assert_redirected_to profile_url
    assert users(:seller).reload.unsplash_banner.present?
    assert_match(/background/i, flash[:notice].to_s)
    follow_redirect!
    assert_select "[data-controller=banner-cooldown]"
    assert_select "[data-banner-cooldown-target=waiting]", text: /Select a new background in .* seconds/
    seconds = css_select("[data-banner-cooldown-target=count]").text.to_i
    assert_includes 115..120, seconds
    assert_select "[data-controller=banner-cooldown] > form", count: 0
  end

  test "cancel keeps the current Unsplash banner" do
    sign_in_as users(:seller)
    original = Unsplash::RandomSunset::FALLBACKS.first
    users(:seller).update!(unsplash_banner: original)

    patch profile_url, params: { user: { refresh_banner: "1" } }
    patch profile_url, params: { user: { cancel_banner: "1" } }
    assert_equal original["id"], users(:seller).reload.unsplash_banner["id"]
    follow_redirect!
    assert_no_match "Use image", response.body
  end

  test "refresh is rate limited per user" do
    sign_in_as users(:seller)
    users(:seller).update!(
      unsplash_banner: Unsplash::RandomSunset::FALLBACKS.first,
      unsplash_banner_refreshed_at: Time.current
    )
    banner_id = users(:seller).unsplash_banner["id"]

    patch profile_url, params: { user: { refresh_banner: "1" } }
    assert_redirected_to profile_url
    assert_match(/select a new background in \d+ seconds/i, flash[:alert].to_s)
    assert_equal banner_id, users(:seller).reload.unsplash_banner["id"]
  end

  test "rejects a non-image banner" do
    sign_in_as users(:seller)
    bad = Tempfile.new([ "note", ".txt" ])
    bad.write("not an image")
    bad.rewind

    patch profile_url, params: {
      user: { banner: Rack::Test::UploadedFile.new(bad.path, "text/plain") }
    }

    assert_response :unprocessable_entity
    assert_not users(:seller).reload.custom_banner?
    assert_match(/JPEG|banner/i, response.body)
  ensure
    bad.close!
  end

  test "edit redirects to show" do
    sign_in_as users(:seller)
    get edit_profile_url
    assert_redirected_to profile_url
  end

  test "update paypal email" do
    sign_in_as users(:buyer)
    patch profile_url, params: {
      user: { paypal_email: "buyer-paypal@example.com" }
    }
    assert_redirected_to profile_url
    assert_equal "buyer-paypal@example.com", users(:buyer).reload.paypal_email
  end

  test "update username" do
    sign_in_as users(:seller)
    patch profile_url, params: { user: { username: "wand-shop" } }
    assert_redirected_to profile_url
    assert_equal "wand-shop", users(:seller).reload.username
    get user_url(users(:seller))
    assert_response :success
  end

  test "update display name" do
    sign_in_as users(:seller)
    patch profile_url, params: { user: { public_name: "Coin Kid" } }
    assert_redirected_to profile_url
    assert_equal "Coin Kid", users(:seller).reload.public_name
    assert_match(/Display name updated/i, flash[:notice].to_s)

    patch profile_url, params: { user: { public_name: "" } }
    assert_redirected_to profile_url
    assert_nil users(:seller).reload.public_name
    assert_match(/cleared/i, flash[:notice].to_s)
  end

  test "saved display name is prefilled in the profile edit field" do
    users(:seller).update!(public_name: "Wand Wizard")
    sign_in_as users(:seller)
    get profile_url
    assert_response :success
    assert_select "input[name='user[public_name]'][value=?]", "Wand Wizard"
    assert_select "[data-inline-edit-target=display]", text: /Wand Wizard/
    assert_no_match "Not set — listings show", response.body
  end

  test "saving a display name then reopening profile still prefills the field" do
    sign_in_as users(:seller)
    patch profile_url, params: { user: { public_name: "The Coin Kid" } }
    assert_redirected_to profile_url

    get profile_url
    assert_response :success
    assert_select "input[name='user[public_name]'][value=?]", "The Coin Kid"
    assert_equal "The Coin Kid", users(:seller).reload.public_name
  end

  test "update name" do
    sign_in_as users(:buyer)
    patch profile_url, params: {
      user: { first_name: "Alex", last_name: "Buyer" }
    }
    assert_redirected_to profile_url
    users(:buyer).reload
    assert_equal "Alex", users(:buyer).first_name
    assert_equal "Buyer", users(:buyer).last_name
  end

  test "buyer can save a default shipping address" do
    sign_in_as users(:buyer)
    patch profile_url, params: { user: valid_ship_to.merge(ship_to_line1: "88 Congress Ave") }
    assert_redirected_to profile_url
    assert_equal "88 Congress Ave", users(:buyer).reload.ship_to_line1
    assert_match(/Shipping address/, flash[:notice].to_s)

    get profile_url
    assert_response :success
    assert_match "88 Congress Ave", response.body
    assert_match "Default ship-to", response.body
  end

  test "profile does not offer a country picker" do
    sign_in_as users(:buyer)
    get profile_url
    assert_response :success
    assert_select "select[name='user[country_code]']", count: 0
    assert_no_match(/>Country</, response.body)
  end

  test "update ignores a submitted country" do
    sign_in_as users(:buyer)
    patch profile_url, params: { user: { country_code: "CA" } }
    assert_redirected_to profile_url
    assert_equal "US", users(:buyer).reload.country_code
  end

  test "update account email" do
    sign_in_as users(:buyer)
    patch profile_url, params: {
      user: { email_address: "new-buyer@example.com" }
    }
    assert_redirected_to profile_url
    assert_equal "new-buyer@example.com", users(:buyer).reload.email_address
  end

  test "invalid email re-renders show" do
    sign_in_as users(:buyer)
    patch profile_url, params: {
      user: { email_address: users(:seller).email_address }
    }
    assert_response :unprocessable_entity
    assert_match "Email address has already been taken", response.body
    assert_select "input[type=submit][value='Save email'][disabled]", count: 0
  end

  test "profile shows delete account with DELETE confirmation" do
    sign_in_as users(:seller)
    get profile_url
    assert_response :success
    assert_match "Delete account and remove all data", response.body
    assert_match "unrecoverable", response.body
    assert_match "Type DELETE to confirm", response.body
  end

  test "destroy requires DELETE confirmation" do
    sign_in_as users(:seller)

    assert_no_difference -> { User.where.not(deleted_at: nil).count } do
      delete profile_url, params: { confirmation: "please" }
    end

    assert_redirected_to profile_url
    assert_match(/Type DELETE/i, flash[:alert].to_s)
    assert_not users(:seller).reload.deleted?
  end

  test "destroy deletes the account and signs out" do
    seller = users(:seller)
    email = seller.email_address
    sign_in_as seller

    delete profile_url, params: { confirmation: "DELETE" }
    assert_redirected_to root_url
    assert_match(/deleted/i, flash[:notice].to_s)
    assert seller.reload.deleted?

    get profile_url
    assert_redirected_to new_session_url

    post session_url, params: { email_address: email, password: "password123" }
    assert_redirected_to new_session_url
  end

  test "admin does not see delete account" do
    sign_in_as users(:admin)
    get profile_url
    assert_response :success
    assert_no_match "Delete account and remove all data", response.body
  end
end
