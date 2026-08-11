require "test_helper"

class PasswordsControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  test "new is public" do
    get new_password_url
    assert_response :success
  end

  test "create always redirects with generic notice" do
    post passwords_url, params: { email_address: "missing@example.com" }
    assert_redirected_to new_session_url
    assert_match(/Password reset instructions sent/i, flash[:notice])
  end

  test "create enqueues mail for existing user" do
    assert_enqueued_with(job: ActionMailer::MailDeliveryJob) do
      post passwords_url, params: { email_address: users(:buyer).email_address }
    end
    assert_redirected_to new_session_url
  end

  test "edit with valid token" do
    token = users(:buyer).password_reset_token
    get edit_password_url(token)
    assert_response :success
  end

  test "edit with invalid token redirects" do
    get edit_password_url("bad-token")
    assert_redirected_to new_password_url
    assert_match(/invalid or has expired/i, flash[:alert])
  end

  test "update resets password" do
    user = users(:buyer)
    token = user.password_reset_token

    patch password_url(token), params: {
      password: "newpassword123",
      password_confirmation: "newpassword123"
    }
    assert_redirected_to new_session_url

    assert User.authenticate_by(email_address: user.email_address, password: "newpassword123")
  end

  test "update with mismatched passwords" do
    token = users(:buyer).password_reset_token
    patch password_url(token), params: {
      password: "newpassword123",
      password_confirmation: "different"
    }
    assert_redirected_to edit_password_url(token)
    assert_match(/did not match/i, flash[:alert])
  end
end
