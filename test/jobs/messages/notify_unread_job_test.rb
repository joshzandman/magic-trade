require "test_helper"

class Messages::NotifyUnreadJobTest < ActiveJob::TestCase
  include ActionMailer::TestHelper

  setup do
    @conversation = conversations(:wand_chat)
    @buyer = users(:buyer)
    @seller = users(:seller)
  end

  test "create enqueues an unread email for 3 minutes later" do
    freeze_time do
      assert_enqueued_with(job: Messages::NotifyUnreadJob, at: 3.minutes.from_now) do
        Message.create!(conversation: @conversation, user: @buyer, body: "Still interested")
      end
    end
  end

  test "sends email when the recipient has not read the message" do
    message = Message.create!(conversation: @conversation, user: @buyer, body: "Can you ship?")

    assert_emails 1 do
      Messages::NotifyUnreadJob.perform_now(message.id)
    end

    email = ActionMailer::Base.deliveries.last
    assert_equal [ @seller.email_address ], email.to
    assert_match "Can you ship?", email.body.encoded
    assert message.reload.email_notified_at.present?
  end

  test "does not email if the recipient opened the thread" do
    message = Message.create!(conversation: @conversation, user: @buyer, body: "Are you there?")
    @conversation.mark_read_for!(@seller)

    assert_no_emails do
      Messages::NotifyUnreadJob.perform_now(message.id)
    end
    assert_nil message.reload.email_notified_at
  end

  test "does not email twice for the same unread burst" do
    first = Message.create!(conversation: @conversation, user: @buyer, body: "First")
    second = Message.create!(conversation: @conversation, user: @buyer, body: "Second")

    assert_emails 1 do
      Messages::NotifyUnreadJob.perform_now(first.id)
      Messages::NotifyUnreadJob.perform_now(second.id)
    end

    assert first.reload.email_notified_at.present?
    assert second.reload.email_notified_at.present?
  end

  test "skips banned recipients" do
    message = Message.create!(conversation: @conversation, user: @buyer, body: "Hello")
    @seller.update!(banned_at: Time.current)

    assert_no_emails do
      Messages::NotifyUnreadJob.perform_now(message.id)
    end
  end
end
