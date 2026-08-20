require "test_helper"

class SupportMessageTest < ActiveSupport::TestCase
  test "requires body" do
    thread = SupportThread.find_or_create_for!(users(:buyer))
    message = SupportMessage.new(support_thread: thread, user: users(:buyer), body: "")
    assert_not message.valid?
    assert_includes message.errors[:body], "can't be blank"
  end

  test "rejects outsider sender" do
    thread = SupportThread.find_or_create_for!(users(:buyer))
    message = SupportMessage.new(support_thread: thread, user: users(:seller), body: "Hijack")
    assert_not message.valid?
    assert_includes message.errors[:user], "is not a participant in this support thread"
  end

  test "notifies admins on first customer message" do
    admin = users(:admin)
    buyer = users(:buyer)
    thread = SupportThread.find_or_create_for!(buyer)

    assert_difference -> { admin.notifications.where(kind: "support_message").count }, 1 do
      SupportMessage.create!(support_thread: thread, user: buyer, body: "I never got my tracking number")
    end

    note = admin.notifications.where(kind: "support_message").order(:id).last
    assert_equal buyer, note.actor
    assert_equal "New support message from #{buyer.display_name}", note.title
    assert_equal "/admin/support_threads/#{thread.id}", note.url
  end

  test "notifies the member when an admin replies" do
    buyer = users(:buyer)
    thread = SupportThread.find_or_create_for!(buyer)
    SupportMessage.create!(support_thread: thread, user: buyer, body: "Need help")

    assert_difference -> { buyer.notifications.where(kind: "support_message").count }, 1 do
      SupportMessage.create!(support_thread: thread, user: users(:admin), body: "On it — checking now.")
    end

    note = buyer.notifications.where(kind: "support_message").order(:id).last
    assert_equal "MagicShire support replied", note.title
    assert_equal "/support", note.url
  end

  test "does not notify the sender" do
    buyer = users(:buyer)
    thread = SupportThread.find_or_create_for!(buyer)

    assert_no_difference -> { buyer.notifications.where(kind: "support_message").count } do
      SupportMessage.create!(support_thread: thread, user: buyer, body: "Hello")
    end
  end

  test "customer reply reopens a done thread" do
    thread = SupportThread.find_or_create_for!(users(:buyer))
    SupportMessage.create!(support_thread: thread, user: users(:buyer), body: "First")
    thread.resolve!(users(:admin))
    assert thread.done?

    SupportMessage.create!(support_thread: thread, user: users(:buyer), body: "Still stuck")
    assert thread.reload.open?
    assert_nil thread.resolved_at
  end

  test "updates last_message_at" do
    thread = SupportThread.find_or_create_for!(users(:buyer))
    freeze_time do
      SupportMessage.create!(support_thread: thread, user: users(:buyer), body: "Bump")
      assert_equal Time.current, thread.reload.last_message_at
    end
  end

  test "customer message starts as sent and becomes read after admin views" do
    thread = SupportThread.find_or_create_for!(users(:buyer))
    message = SupportMessage.create!(support_thread: thread, user: users(:buyer), body: "Need help")

    assert_not message.read_by_recipient?
    assert_equal "sent", message.receipt_label
    assert message.latest_from_customer?

    thread.mark_read_for_admins!
    assert message.reload.read_by_recipient?
    assert_equal "read", message.receipt_label
  end

  test "only the latest customer message shows a receipt" do
    thread = SupportThread.find_or_create_for!(users(:buyer))
    first = SupportMessage.create!(support_thread: thread, user: users(:buyer), body: "First")
    second = SupportMessage.create!(support_thread: thread, user: users(:buyer), body: "Second")

    assert_not first.latest_from_customer?
    assert second.latest_from_customer?
  end

  test "first message of the day is flagged for a day header" do
    thread = SupportThread.find_or_create_for!(users(:buyer))
    first = SupportMessage.create!(support_thread: thread, user: users(:buyer), body: "Morning")
    second = SupportMessage.create!(support_thread: thread, user: users(:buyer), body: "Still here")

    assert first.first_on_calendar_day?
    assert_not second.first_on_calendar_day?
  end

  test "staff reply starts as sent and becomes read after the member views" do
    thread = SupportThread.find_or_create_for!(users(:buyer))
    SupportMessage.create!(support_thread: thread, user: users(:buyer), body: "Need help")
    reply = SupportMessage.create!(support_thread: thread, user: users(:admin), body: "On it")

    assert_not reply.read_by_recipient?
    assert_equal "sent", reply.receipt_label
    assert reply.latest_from_sender?

    thread.mark_read_for_user!
    assert reply.reload.read_by_recipient?
    assert_equal "read", reply.receipt_label
  end

  test "only the latest staff message shows a receipt" do
    thread = SupportThread.find_or_create_for!(users(:buyer))
    SupportMessage.create!(support_thread: thread, user: users(:buyer), body: "Need help")
    first = SupportMessage.create!(support_thread: thread, user: users(:admin), body: "First")
    second = SupportMessage.create!(support_thread: thread, user: users(:admin), body: "Second")

    assert_not first.latest_from_sender?
    assert second.latest_from_sender?
  end
end
