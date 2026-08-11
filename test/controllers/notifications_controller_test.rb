require "test_helper"

class NotificationsControllerTest < ActionDispatch::IntegrationTest
  test "index requires auth" do
    get notifications_url
    assert_redirected_to new_session_url
  end

  test "index shows user notifications" do
    sign_in_as users(:buyer)
    get notifications_url
    assert_response :success
    assert_match "Demo Seller listed", response.body
  end

  test "mark_read marks notification and redirects to url" do
    sign_in_as users(:buyer)
    note = notifications(:buyer_unread)
    assert_nil note.read_at

    post mark_read_notification_url(note)
    assert_redirected_to note.url
    assert note.reload.read_at.present?
  end

  test "mark_read only allows own notifications" do
    sign_in_as users(:buyer)
    note = notifications(:admin_unread)
    post mark_read_notification_url(note)
    assert_response :not_found
    assert_nil note.reload.read_at
  end

  test "mark_all_read clears unread" do
    sign_in_as users(:buyer)
    assert users(:buyer).notifications.unread.exists?

    post mark_all_read_notifications_url
    assert_redirected_to notifications_url
    assert_equal 0, users(:buyer).notifications.unread.count
  end

  test "mark_all_read turbo stream" do
    sign_in_as users(:buyer)
    post mark_all_read_notifications_url, as: :turbo_stream
    assert_response :success
    assert_equal 0, users(:buyer).notifications.unread.count
  end
end
