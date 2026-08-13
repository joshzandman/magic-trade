require "test_helper"

class PresencesControllerTest < ActionDispatch::IntegrationTest
  test "signed-in member heartbeat is counted as on site" do
    sign_in_as users(:buyer)

    assert_difference "Presence.count", 1 do
      post presence_url, params: { path: "/listings/1" }
    end
    assert_response :no_content

    presence = Presence.find_by!(user: users(:buyer))
    assert_equal "/listings/1", presence.path
    assert_equal 1, Presence.online.members.count
    assert_equal 0, Presence.online.guests.count

    post presence_url, params: { path: "/purchases" }
    assert_equal 1, Presence.count
    assert_equal "/purchases", presence.reload.path
    assert_equal 1, Visit.where(kind: "member", visited_on: Date.current).count
  end

  test "guest heartbeat is counted separately" do
    assert_difference "Presence.count", 1 do
      post presence_url, params: { path: "/listings" }
    end
    assert_response :no_content
    assert_equal 1, Presence.online.guests.count
    assert_equal 0, Presence.online.members.count

    post presence_url, params: { path: "/how-it-works" }
    assert_equal 1, Presence.online.guests.count
    assert_equal "/how-it-works", Presence.guests.sole.path
    assert_equal 1, Visit.where(kind: "guest", visited_on: Date.current).count
  end

  test "ignores protocol-relative paths" do
    sign_in_as users(:buyer)
    post presence_url, params: { path: "//evil.test" }
    assert_equal "/", Presence.find_by!(user: users(:buyer)).path
  end

  test "bots do not count as guests" do
    assert_no_difference "Presence.count" do
      post presence_url, params: { path: "/listings" },
           headers: { "User-Agent" => "Googlebot/2.1" }
    end
    assert_response :no_content
  end
end
