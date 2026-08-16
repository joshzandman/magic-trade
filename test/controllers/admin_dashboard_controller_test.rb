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

  test "admin nav is a dropdown of dashboard live users and support" do
    sign_in_as users(:admin)
    get root_url
    assert_response :success
    assert_select "nav [aria-label=Admin]" do
      assert_select "a[href=?]", admin_root_path, text: "Dashboard"
      assert_select "a[href=?]", admin_root_path(anchor: "pending-approvals"), text: /Pending approvals/
      assert_select "a[href=?]", admin_live_path, text: "Live"
      assert_select "a[href=?]", admin_users_path, text: "Users"
      assert_select "a[href=?]", admin_support_threads_path, text: /Support/
    end
    assert_select "nav > a", text: "Live", count: 0
    assert_select "nav > a", text: "Users", count: 0
    assert_select "nav > a", text: "Support", count: 0
  end
end
