require "test_helper"

class SupportThreadTest < ActiveSupport::TestCase
  test "one thread per member" do
    thread = SupportThread.find_or_create_for!(users(:buyer))
    again = SupportThread.find_or_create_for!(users(:buyer))
    assert_equal thread, again
  end

  test "rejects admin as the customer" do
    assert_raises(ArgumentError) { SupportThread.find_or_create_for!(users(:admin)) }

    thread = SupportThread.new(user: users(:admin))
    assert_not thread.valid?
    assert_includes thread.errors[:user], "admins use the support inbox"
  end

  test "resolve marks done and reopen restores open" do
    thread = SupportThread.find_or_create_for!(users(:buyer))
    admin = users(:admin)

    thread.resolve!(admin)
    assert thread.done?
    assert_equal admin, thread.resolved_by
    assert thread.resolved_at.present?

    note = users(:buyer).notifications.where(kind: "system").order(:id).last
    assert_equal "Support closed your chat", note.title
    assert_equal "Reply to open it back up.", note.body
    assert_equal "/support", note.url

    thread.reopen!
    assert thread.open?
    assert_nil thread.resolved_at
    assert_nil thread.resolved_by
  end

  test "member subtitle names the first admin who replies" do
    thread = SupportThread.find_or_create_for!(users(:buyer))
    SupportMessage.create!(support_thread: thread, user: users(:buyer), body: "Need help")

    assert_equal "Send us a message", thread.member_subtitle

    SupportMessage.create!(support_thread: thread, user: users(:admin), body: "Happy to help")
    assert_equal "Support has joined the chat", thread.reload.member_subtitle

    thread.resolve!(users(:admin))
    assert_equal "Send us a message", thread.reload.member_subtitle
  end

  test "mark_read_for_admins removes support alerts" do
    thread = SupportThread.find_or_create_for!(users(:buyer))
    SupportMessage.create!(support_thread: thread, user: users(:buyer), body: "Need help")
    assert users(:admin).notifications.where(kind: "support_message").exists?

    thread.mark_read_for_admins!
    assert_equal 0, users(:admin).notifications.where(kind: "support_message").count
  end

  test "unread counts ignore own messages" do
    thread = SupportThread.find_or_create_for!(users(:buyer))
    SupportMessage.create!(support_thread: thread, user: users(:buyer), body: "Need help with an order")

    assert_not thread.unread_for_user?
    assert thread.unread_for_admins?

    thread.mark_read_for_admins!
    assert_not thread.reload.unread_for_admins?

    SupportMessage.create!(support_thread: thread, user: users(:admin), body: "Happy to help.")
    assert thread.reload.unread_for_user?
    assert_not thread.unread_for_admins?
  end
end
