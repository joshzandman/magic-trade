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
  end
end
