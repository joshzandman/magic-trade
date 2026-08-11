require "test_helper"

class MessageTest < ActiveSupport::TestCase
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
end
