require "test_helper"

class UsersControllerTest < ActionDispatch::IntegrationTest
  test "show is public" do
    get user_url(users(:seller))
    assert_response :success
    assert_match users(:seller).display_name, response.body
  end

  test "profile shows active and sold listings by default" do
    get user_url(users(:seller))
    assert_response :success
    assert_match listings(:active_wand).title, response.body
    assert_match listings(:sold_item).title, response.body
    assert_match "Sold", response.body
  end

  test "filter hide sold shows only active" do
    get user_url(users(:seller), filter: "active")
    assert_response :success
    assert_match listings(:active_wand).title, response.body
    assert_no_match listings(:sold_item).title, response.body
  end

  test "does not show draft or removed listings" do
    removed = listings(:cheap_silks)
    removed.update_column(:status, "removed")
    removed.update_column(:user_id, users(:seller).id)

    get user_url(users(:seller))
    assert_no_match listings(:draft_item).title, response.body
    assert_no_match removed.title, response.body
  end
end
