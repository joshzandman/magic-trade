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

  test "mark_read on message alert clears conversation unread badge" do
    conversation = conversations(:wand_chat)
    seller = users(:seller)
    buyer = users(:buyer)

    message = Message.create!(conversation: conversation, user: buyer, body: "Quick question")
    note = seller.notifications.unread.where(kind: "new_message", notifiable: message).sole
    assert conversation.unread_for?(seller)

    sign_in_as seller
    post mark_read_notification_url(note)

    assert_redirected_to conversation_url(conversation)
    assert note.reload.read_at.present?
    assert_not conversation.reload.unread_for?(seller)
    assert_equal 0, seller.notifications.unread.where(kind: "new_message").count
  end

  test "mark_read on a support reply removes the alert" do
    buyer = users(:buyer)
    thread = SupportThread.find_or_create_for!(buyer)
    SupportMessage.create!(support_thread: thread, user: buyer, body: "Need help")
    SupportMessage.create!(support_thread: thread, user: users(:admin), body: "On it")
    note = buyer.notifications.unread.where(kind: "support_message").sole

    sign_in_as buyer
    post mark_read_notification_url(note)

    assert_redirected_to support_url
    assert_not Notification.exists?(note.id)
    assert_equal 0, buyer.notifications.where(kind: "support_message").count
  end

  test "clicking a closed-chat support alert removes it without leaving a read record" do
    buyer = users(:buyer)
    thread = SupportThread.find_or_create_for!(buyer)
    SupportMessage.create!(support_thread: thread, user: buyer, body: "Need help")
    thread.resolve!(users(:admin))
    note = buyer.notifications.where(kind: "system", notifiable: thread).sole

    sign_in_as buyer
    post mark_read_notification_url(note)

    assert_redirected_to support_url
    assert_not Notification.exists?(note.id)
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

  test "destroy removes own notification" do
    sign_in_as users(:buyer)
    note = notifications(:buyer_unread)

    assert_difference -> { users(:buyer).notifications.count }, -1 do
      delete notification_url(note)
    end

    assert_redirected_to notifications_url
    assert_not Notification.exists?(note.id)
  end

  test "destroy turbo stream removes item" do
    sign_in_as users(:buyer)
    note = notifications(:buyer_unread)

    delete notification_url(note), as: :turbo_stream
    assert_response :success
    assert_not Notification.exists?(note.id)
  end

  test "destroy cannot remove another users notification" do
    sign_in_as users(:buyer)
    note = notifications(:admin_unread)

    assert_no_difference "Notification.count" do
      delete notification_url(note)
    end

    assert_response :not_found
  end

  test "destroy_all clears all alerts for current user" do
    sign_in_as users(:buyer)
    admin_count = users(:admin).notifications.count
    assert users(:buyer).notifications.exists?

    delete destroy_all_notifications_url
    assert_redirected_to notifications_url
    assert_equal 0, users(:buyer).notifications.count
    assert_equal admin_count, users(:admin).notifications.count
  end
end
