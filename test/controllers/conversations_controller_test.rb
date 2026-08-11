require "test_helper"

class ConversationsControllerTest < ActionDispatch::IntegrationTest
  test "requires authentication" do
    get conversations_url
    assert_redirected_to new_session_url
  end

  test "index lists current user conversations" do
    sign_in_as users(:buyer)
    get conversations_url
    assert_response :success
    assert_match "Messages", response.body
    assert_match listings(:active_wand).title, response.body
  end

  test "show marks conversation read and clears message alerts" do
    conversation = conversations(:wand_chat)
    seller = users(:seller)
    buyer = users(:buyer)

    Message.create!(conversation: conversation, user: buyer, body: "Hello again")
    assert seller.notifications.unread.where(kind: "new_message").exists?
    assert conversation.unread_for?(seller)

    sign_in_as seller
    get conversation_url(conversation)
    assert_response :success

    assert_not conversation.reload.unread_for?(seller)
    assert_equal 0, seller.notifications.unread.where(kind: "new_message").count
  end

  test "create starts conversation from listing as buyer" do
    sign_in_as users(:buyer)
    listing = listings(:cheap_silks)

    assert_difference "Conversation.count", 1 do
      post listing_conversations_url(listing)
    end

    conversation = Conversation.order(:id).last
    assert_equal listing, conversation.listing
    assert_equal users(:buyer), conversation.buyer
    assert_equal listing.user, conversation.seller
    assert_redirected_to conversation_url(conversation)
  end

  test "create reuses existing conversation" do
    sign_in_as users(:buyer)
    listing = listings(:active_wand)

    assert_no_difference "Conversation.count" do
      post listing_conversations_url(listing)
    end

    assert_redirected_to conversation_url(conversations(:wand_chat))
  end

  test "seller cannot start conversation on own listing" do
    sign_in_as users(:seller)

    assert_no_difference "Conversation.count" do
      post listing_conversations_url(listings(:active_wand))
    end

    assert_redirected_to listing_url(listings(:active_wand))
  end

  test "show conversation for participant" do
    sign_in_as users(:seller)
    get conversation_url(conversations(:wand_chat))
    assert_response :success
    assert_match "is the wand still available", response.body.downcase
  end

  test "show forbidden for outsider" do
    sign_in_as users(:admin)
    get conversation_url(conversations(:wand_chat))
    assert_response :not_found
  end

  test "show marks conversation read" do
    sign_in_as users(:seller)
    conversation = conversations(:wand_chat)
    assert conversation.unread_for?(users(:seller))

    get conversation_url(conversation)
    assert_response :success
    assert_not conversation.reload.unread_for?(users(:seller))
  end

  test "archive hides conversation from inbox" do
    sign_in_as users(:buyer)
    conversation = conversations(:wand_chat)

    post archive_conversation_url(conversation)
    assert_redirected_to conversations_url
    assert conversation.reload.archived_for?(users(:buyer))

    get conversations_url
    assert_response :success
    assert_no_match listings(:active_wand).title, response.body
  end

  test "archived index lists archived conversations" do
    sign_in_as users(:buyer)
    conversation = conversations(:wand_chat)
    conversation.archive_for!(users(:buyer))

    get archived_conversations_url
    assert_response :success
    assert_match "Archived messages", response.body
    assert_match listings(:active_wand).title, response.body
  end

  test "unarchive restores conversation to inbox" do
    sign_in_as users(:buyer)
    conversation = conversations(:wand_chat)
    conversation.archive_for!(users(:buyer))

    post unarchive_conversation_url(conversation)
    assert_redirected_to conversation_url(conversation)
    assert_not conversation.reload.archived_for?(users(:buyer))

    get conversations_url
    assert_match listings(:active_wand).title, response.body
  end
end
