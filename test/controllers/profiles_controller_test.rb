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
