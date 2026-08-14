require "test_helper"

class AuthenticationTest < ActionDispatch::IntegrationTest
  test "sign up requires first and last name" do
    assert_no_difference "User.count" do
      post registration_url, params: {
        user: {
          email_address: "newbie@example.com",
          password: "password123",
          password_confirmation: "password123"
        }
      }
    end
    assert_response :unprocessable_entity
  end

  test "sign up creates user and session" do
    assert_difference "User.count", 1 do
      post registration_url, params: {
        user: {
          first_name: "New",
          last_name: "User",
          email_address: "newbie@example.com",
          usa_confirmed: "1",
          password: "password123",
          password_confirmation: "password123"
        }
      }
    end
    assert_redirected_to root_url
    follow_redirect!
    assert_response :success
  end

  test "sign in and sign out" do
    post session_url, params: {
      email_address: users(:buyer).email_address,
      password: "password123"
    }
    assert_response :redirect

    delete session_url
    assert_redirected_to root_url
  end
end
