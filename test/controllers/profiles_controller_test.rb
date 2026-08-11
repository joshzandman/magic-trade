require "test_helper"

class ProfilesControllerTest < ActionDispatch::IntegrationTest
  test "show requires auth" do
    get profile_url
    assert_redirected_to new_session_url
  end

  test "show and edit" do
    sign_in_as users(:seller)
    get profile_url
    assert_response :success

    get edit_profile_url
    assert_response :success
  end

  test "update paypal email" do
    sign_in_as users(:buyer)
    patch profile_url, params: {
      user: {
        first_name: "Demo",
        last_name: "Buyer",
        paypal_email: "buyer-paypal@example.com"
      }
    }
    assert_redirected_to profile_url
    assert_equal "buyer-paypal@example.com", users(:buyer).reload.paypal_email
  end
end
