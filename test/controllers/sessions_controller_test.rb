require "test_helper"

class SessionsControllerTest < ActionDispatch::IntegrationTest
  test "new is public" do
    get new_session_url
    assert_response :success
  end

  test "create with valid credentials" do
    post session_url, params: {
      email_address: users(:buyer).email_address,
      password: "password123"
    }
    assert_response :redirect
    follow_redirect!
    assert_response :success
  end

  test "create with invalid credentials" do
    post session_url, params: {
      email_address: users(:buyer).email_address,
      password: "wrong"
    }
    assert_redirected_to new_session_url
    assert_match(/Try another/i, flash[:alert])
  end

  test "destroy signs out" do
    sign_in_as users(:buyer)
    delete session_url
    assert_redirected_to new_session_url

    get profile_url
    assert_redirected_to new_session_url
  end
end
