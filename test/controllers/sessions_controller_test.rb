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

  test "flash alert is a centered overlay" do
    post session_url, params: {
      email_address: users(:buyer).email_address,
      password: "wrong"
    }
    follow_redirect!
    assert_response :success
    assert_select ".flash-overlay" do
      assert_select ".flash-alert", text: /Try another/i
    end
    assert_select "main .flash-overlay", count: 0

    css = File.read(Rails.root.join("app/assets/tailwind/application.css"))
    assert_match(/\.flash-overlay\s*\{[^}]*align-items:\s*center/m, css)
    assert_match(/\.flash-overlay\s*\{[^}]*justify-content:\s*center/m, css)
    assert_match(/\.flash-overlay \.flash-alert[^{]*\{[^}]*text-align:\s*center/m, css)
  end

  test "destroy signs out" do
    sign_in_as users(:buyer)
    delete session_url
    assert_redirected_to root_url

    get profile_url
    assert_redirected_to new_session_url
  end

  test "banned user cannot sign in" do
    buyer = users(:buyer)
    buyer.update!(banned_at: Time.current)

    post session_url, params: {
      email_address: buyer.email_address,
      password: "password123"
    }
    assert_redirected_to new_session_url
    assert_match(/no longer active/i, flash[:alert].to_s)

    get profile_url
    assert_redirected_to new_session_url
  end

  test "signing out while viewing as a user returns to admin" do
    sign_in_as users(:admin)
    post impersonate_admin_user_url(users(:seller))
    follow_redirect!

    delete session_url
    assert_redirected_to admin_root_url
    follow_redirect!
    assert_response :success
    assert_no_match "Viewing as", response.body
  end
end
