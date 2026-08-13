require "test_helper"

class Admin::ImpersonationsControllerTest < ActionDispatch::IntegrationTest
  test "stop returns the admin to the dashboard" do
    sign_in_as users(:admin)
    post impersonate_admin_user_url(users(:seller))
    follow_redirect!

    delete admin_impersonation_url
    assert_redirected_to admin_root_url
    follow_redirect!
    assert_response :success
    assert_no_match "Viewing as", response.body
    assert_match "Dashboard", response.body
  end

  test "stop without impersonating is a no-op" do
    sign_in_as users(:admin)
    delete admin_impersonation_url
    assert_redirected_to root_url
  end
end
