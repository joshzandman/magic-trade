require "test_helper"

class AdminDashboardControllerTest < ActionDispatch::IntegrationTest
  test "guest redirected" do
    get admin_root_url
    assert_redirected_to new_session_url
  end

  test "member forbidden" do
    sign_in_as users(:buyer)
    get admin_root_url
    assert_redirected_to root_url
  end

  test "admin can view" do
    sign_in_as users(:admin)
    get admin_root_url
    assert_response :success
    assert_match "Dashboard", response.body
  end
end
