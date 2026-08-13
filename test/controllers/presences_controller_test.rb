require "test_helper"

class PresencesControllerTest < ActionDispatch::IntegrationTest
  test "requires authentication" do
    post presence_url, params: { path: "/listings" }
    assert_redirected_to new_session_url
  end

  test "signed-in member heartbeat is counted as on site" do
    sign_in_as users(:buyer)

    assert_difference "Presence.count", 1 do
      post presence_url, params: { path: "/listings/1" }
    end
    assert_response :no_content

    presence = Presence.find_by!(user: users(:buyer))
    assert_equal "/listings/1", presence.path
    assert_equal 1, Presence.online.count

    post presence_url, params: { path: "/purchases" }
    assert_equal 1, Presence.count
    assert_equal "/purchases", presence.reload.path
  end

  test "ignores protocol-relative paths" do
    sign_in_as users(:buyer)
    post presence_url, params: { path: "//evil.test" }
    assert_equal "/", Presence.find_by!(user: users(:buyer)).path
  end
end
