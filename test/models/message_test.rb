require "test_helper"

class MessageTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  test "requires body" do
    message = Message.new(conversation: conversations(:wand_chat), user: users(:buyer), body: "")
    assert_not message.valid?
    assert_includes message.errors[:body], "can't be blank"
  end

  test "rejects non-participant sender" do
    message = Message.new(conversation: conversations(:wand_chat), user: users(:admin), body: "Nope")
    assert_not message.valid?
    assert_includes message.errors[:user], "is not a participant in this conversation"
  end

  test "creates notification for recipient on first message" do
    listing = listings(:cheap_silks)
    buyer = users(:buyer)
    seller = listing.user
    conversation = Conversation.find_or_create_for!(listing: listing, buyer: buyer)

    assert_difference -> { seller.notifications.where(kind: "new_message").count }, 1 do
      Message.create!(conversation: conversation, user: buyer, body: "Is this still available?")
    end

    note = seller.notifications.where(kind: "new_message").order(:created_at).last
    assert_equal buyer, note.actor
    assert_equal "New message from #{buyer.display_name}", note.title
    assert_includes note.body, listing.title
    assert_equal "/conversations/#{conversation.id}", note.url
  end

  test "creates notification for recipient on reply" do
    conversation = conversations(:wand_chat)
    seller = users(:seller)
    buyer = users(:buyer)

    assert_difference -> { buyer.notifications.where(kind: "new_message").count }, 1 do
      Message.create!(conversation: conversation, user: seller, body: "Yes — still available!")
    end

    note = buyer.notifications.where(kind: "new_message").order(:created_at).last
    assert_equal seller, note.actor
    assert_equal "#{seller.display_name} replied", note.title
    assert_includes note.body, "Yes — still available"
    assert_equal "/conversations/#{conversation.id}", note.url
  end

  test "does not notify the sender" do
    conversation = conversations(:wand_chat)
    buyer = users(:buyer)

    assert_no_difference -> { buyer.notifications.where(kind: "new_message").count } do
      Message.create!(conversation: conversation, user: buyer, body: "Just checking in.")
    end
  end

  test "updates conversation last_message_at" do
    conversation = conversations(:wand_chat)
    freeze_time do
      Message.create!(conversation: conversation, user: users(:buyer), body: "Bump")
      assert_equal Time.current, conversation.reload.last_message_at
    end
  end

  test "buyer message starts as sent and becomes read after seller views" do
    conversation = conversations(:wand_chat)
    message = Message.create!(conversation: conversation, user: users(:buyer), body: "Still interested")

    assert message.latest_from_sender?
    assert_not message.read_by_recipient?
    assert_equal "sent", message.receipt_label

    conversation.mark_read_for!(users(:seller))
    assert message.reload.read_by_recipient?
    assert_equal "read", message.receipt_label
  end

  test "schedules an unread email after create" do
    assert_enqueued_with(job: Messages::NotifyUnreadJob) do
      Message.create!(conversation: conversations(:wand_chat), user: users(:buyer), body: "Ping")
    end
  end

  test "only the latest message from a sender shows a receipt" do
    conversation = conversations(:wand_chat)
    first = Message.create!(conversation: conversation, user: users(:buyer), body: "First")
    second = Message.create!(conversation: conversation, user: users(:buyer), body: "Second")

    assert_not first.latest_from_sender?
    assert second.latest_from_sender?
  end
end
