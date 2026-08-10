require "test_helper"

class AdminTest < ActionDispatch::IntegrationTest
  test "admin can open dashboard" do
    sign_in_as users(:admin)
    get admin_root_url
    assert_response :success
    assert_match "Dashboard", response.body
    assert_match "Total paid to sellers", response.body
  end

  test "member cannot open admin" do
    sign_in_as users(:buyer)
    get admin_root_url
    assert_redirected_to root_url
  end

  test "guest redirected to sign in" do
    get admin_root_url
    assert_redirected_to new_session_url
  end
end
