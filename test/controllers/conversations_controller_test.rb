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
    assert_select "[data-controller=chat-scroll].overflow-y-auto.min-h-0"

    assert_not conversation.reload.unread_for?(seller)
    assert_equal 0, seller.notifications.unread.where(kind: "new_message").count
  end

  test "new compose does not create a conversation until first message" do
    sign_in_as users(:buyer)
    listing = listings(:cheap_silks)

    assert_no_difference "Conversation.count" do
      get new_listing_conversation_url(listing)
    end

    assert_response :success
    assert_match "Start the conversation", response.body
    assert_match listing.title, response.body
  end

  test "buyer can message seller on a sold listing they purchased" do
    sign_in_as users(:buyer)
    listing = listings(:sold_item)
    assert listing.sold?
    assert orders(:paid_sale).buyer_id == users(:buyer).id

    get new_listing_conversation_url(listing)
    assert_response :success
    assert_match "Start the conversation", response.body
  end

  test "stranger cannot message sold listing" do
    sign_in_as users(:other_seller)
    get new_listing_conversation_url(listings(:sold_item))
    assert_redirected_to listings_url
  end

  test "new redirects to existing conversation when messages already exist" do
    sign_in_as users(:buyer)
    get new_listing_conversation_url(listings(:active_wand))
    assert_redirected_to conversation_url(conversations(:wand_chat))
  end

  test "message seller does not unarchive until a new message is sent" do
    sign_in_as users(:buyer)
    conversation = conversations(:wand_chat)
    conversation.archive_for!(users(:buyer))
    assert conversation.archived_for?(users(:buyer))

    get new_listing_conversation_url(listings(:active_wand))
    assert_redirected_to conversation_url(conversation)
    assert conversation.reload.archived_for?(users(:buyer)),
           "opening Message seller must not unarchive without a new message"

    post conversation_messages_url(conversation), params: {
      message: { body: "Still interested!" }
    }
    assert_redirected_to conversation_url(conversation)
    assert_not conversation.reload.archived_for?(users(:buyer)),
               "sending a message should unarchive the conversation"
  end

  test "create with message body creates conversation and first message" do
    sign_in_as users(:buyer)
    listing = listings(:cheap_silks)

    assert_difference [ "Conversation.count", "Message.count" ], 1 do
      post listing_conversations_url(listing), params: {
        message: { body: "Is this still available?" }
      }
    end

    conversation = Conversation.order(:id).last
    assert_equal listing, conversation.listing
    assert_equal users(:buyer), conversation.buyer
    assert_equal listing.user, conversation.seller
    assert_equal "Is this still available?", conversation.messages.sole.body
    assert_redirected_to conversation_url(conversation)
  end

  test "create without message body does not create conversation" do
    sign_in_as users(:buyer)
    listing = listings(:cheap_silks)

    assert_no_difference [ "Conversation.count", "Message.count" ] do
      post listing_conversations_url(listing), params: {
        message: { body: "   " }
      }
    end

    assert_response :unprocessable_entity
    assert_match(/blank/i, response.body)
  end

  test "seller cannot start conversation on own listing" do
    sign_in_as users(:seller)

    assert_no_difference "Conversation.count" do
      get new_listing_conversation_url(listings(:active_wand))
    end

    assert_redirected_to listing_url(listings(:active_wand))
  end

  test "show conversation for participant" do
    sign_in_as users(:seller)
    get conversation_url(conversations(:wand_chat))
    assert_response :success
    assert_match "is the wand still available", response.body.downcase
  end

  test "buyer sees sent on their last message until the seller reads" do
    conversation = conversations(:wand_chat)
    Message.create!(conversation: conversation, user: users(:buyer), body: "Can you ship?")

    sign_in_as users(:buyer)
    get conversation_url(conversation)
    assert_response :success
    assert_match ">sent<", response.body
    assert_no_match ">read<", response.body

    conversation.mark_read_for!(users(:seller))
    get conversation_url(conversation)
    assert_response :success
    assert_match ">read<", response.body
  end

  test "only the last outgoing message shows a receipt" do
    conversation = conversations(:wand_chat)
    Message.create!(conversation: conversation, user: users(:buyer), body: "First question")
    Message.create!(conversation: conversation, user: users(:buyer), body: "Second question")

    sign_in_as users(:buyer)
    get conversation_url(conversation)
    assert_response :success
    assert_equal 1, response.body.scan(">sent<").size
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

  test "banned other party hides reply on open and archived chats" do
    seller = users(:seller)
    Users::Ban.call(user: seller, by: users(:admin))
    conversation = conversations(:wand_chat)

    sign_in_as users(:buyer)
    get conversation_url(conversation)
    assert_response :success
    assert_match(/is no longer active/i, response.body)
    assert_no_match 'id="new_message"', response.body
    assert_no_match 'value="Reply"', response.body

    conversation.archive_for!(users(:buyer))
    get archived_conversations_url
    assert_response :success
    assert_match "is no longer active", response.body

    get conversation_url(conversation)
    assert_response :success
    assert_match(/is no longer active/i, response.body)
    assert_no_match 'id="new_message"', response.body
    assert_no_match 'value="Reply"', response.body
  end

  test "unbanning restores the reply form" do
    seller = users(:seller)
    Users::Ban.call(user: seller, by: users(:admin))
    Users::Unban.call(user: seller, by: users(:admin))

    sign_in_as users(:buyer)
    get conversation_url(conversations(:wand_chat))
    assert_response :success
    assert_match 'id="new_message"', response.body
    assert_match 'value="Reply"', response.body
    assert_no_match(/is no longer active/i, response.body)
  end

  test "deleted other party hides reply like a banned user" do
    Users::DeleteAccount.call(user: users(:seller), confirmation: "DELETE")
    conversation = conversations(:wand_chat)

    sign_in_as users(:buyer)
    get conversation_url(conversation)
    assert_response :success
    assert_match(/is no longer active/i, response.body)
    assert_no_match 'id="new_message"', response.body
    assert_no_match 'value="Reply"', response.body

    conversation.archive_for!(users(:buyer))
    get archived_conversations_url
    assert_response :success
    assert_match "is no longer active", response.body
  end

  test "cannot start a new conversation with a banned seller" do
    Users::Ban.call(user: users(:seller), by: users(:admin))
    listing = listings(:sold_item)

    sign_in_as users(:buyer)
    get new_listing_conversation_url(listing)
    assert_redirected_to listing_url(listing)

    assert_no_difference "Message.count" do
      post listing_conversations_url(listing), params: {
        message: { body: "About my order" }
      }
    end
    assert_redirected_to listing_url(listing)
  end
end
