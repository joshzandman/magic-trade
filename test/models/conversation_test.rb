require "test_helper"

class ConversationTest < ActiveSupport::TestCase
  test "find_or_create_for creates listing-scoped buyer seller thread" do
    listing = listings(:cheap_silks)
    buyer = users(:buyer)

    conversation = Conversation.find_or_create_for!(listing: listing, buyer: buyer)

    assert_equal listing, conversation.listing
    assert_equal buyer, conversation.buyer
    assert_equal listing.user, conversation.seller
  end

  test "find_or_create_for reuses existing conversation" do
    listing = listings(:active_wand)
    buyer = users(:buyer)

    first = Conversation.find_or_create_for!(listing: listing, buyer: buyer)
    second = Conversation.find_or_create_for!(listing: listing, buyer: buyer)

    assert_equal first.id, second.id
  end

  test "buyer cannot message own listing" do
    listing = listings(:active_wand)

    assert_raises(ArgumentError) do
      Conversation.find_or_create_for!(listing: listing, buyer: listing.user)
    end
  end

  test "participant and other party helpers" do
    conversation = conversations(:wand_chat)

    assert conversation.participant?(users(:buyer))
    assert conversation.participant?(users(:seller))
    assert_not conversation.participant?(users(:admin))

    assert_equal users(:seller), conversation.other_party(users(:buyer))
    assert_equal users(:buyer), conversation.other_party(users(:seller))
  end

  test "unread tracking" do
    conversation = conversations(:wand_chat)
    seller = users(:seller)

    assert conversation.unread_for?(seller)
    conversation.mark_read_for!(seller)
    assert_not conversation.unread_for?(seller)
  end

  test "mark_read_for clears new_message alerts for that conversation" do
    conversation = conversations(:wand_chat)
    seller = users(:seller)
    buyer = users(:buyer)

    Message.create!(conversation: conversation, user: buyer, body: "Ping")
    assert seller.notifications.unread.where(kind: "new_message").exists?

    conversation.mark_read_for!(seller)

    assert_equal 0, seller.notifications.unread.where(kind: "new_message").count
    assert_not conversation.unread_for?(seller)
  end

  test "archive is per participant" do
    conversation = conversations(:wand_chat)
    buyer = users(:buyer)
    seller = users(:seller)

    assert_no_difference -> { buyer.notifications.count + seller.notifications.count } do
      conversation.archive_for!(buyer)
    end
    assert conversation.archived_for?(buyer)
    assert_not conversation.archived_for?(seller)

    assert_includes Conversation.archived_for(buyer), conversation
    assert_not_includes Conversation.active_for(buyer), conversation
    assert_includes Conversation.active_for(seller), conversation
  end

  test "new message unarchives both participants" do
    conversation = conversations(:wand_chat)
    conversation.archive_for!(users(:buyer))
    conversation.archive_for!(users(:seller))

    Message.create!(conversation: conversation, user: users(:buyer), body: "Still around?")

    conversation.reload
    assert_not conversation.archived_for?(users(:buyer))
    assert_not conversation.archived_for?(users(:seller))
  end
end
