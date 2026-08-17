require "test_helper"

class MessagesControllerTest < ActionDispatch::IntegrationTest
  test "participant can post a message" do
    sign_in_as users(:seller)
    conversation = conversations(:wand_chat)

    assert_difference "Message.count", 1 do
      post conversation_messages_url(conversation), params: {
        message: { body: "Yes, still available!" }
      }
    end

    assert_redirected_to conversation_url(conversation)
    message = Message.order(:id).last
    assert_equal "Yes, still available!", message.body
    assert_equal users(:seller), message.user
  end

  test "outsider cannot post" do
    sign_in_as users(:admin)
    conversation = conversations(:wand_chat)

    assert_no_difference "Message.count" do
      post conversation_messages_url(conversation), params: {
        message: { body: "Hijack" }
      }
    end

    assert_response :not_found
  end

  test "empty body is rejected" do
    sign_in_as users(:buyer)
    conversation = conversations(:wand_chat)

    assert_no_difference "Message.count" do
      post conversation_messages_url(conversation), params: {
        message: { body: "   " }
      }
    end

    assert_response :unprocessable_entity
  end

  test "turbo stream response resets form" do
    sign_in_as users(:buyer)
    conversation = conversations(:wand_chat)

    post conversation_messages_url(conversation),
         params: { message: { body: "Can you ship to NYC?" } },
         as: :turbo_stream

    assert_response :success
    assert_match "new_message", response.body
    assert_match "Can you ship to NYC?", response.body
    assert_match "messages", response.body
  end

  test "posting a message creates an in-app alert for the other party" do
    sign_in_as users(:buyer)
    conversation = conversations(:wand_chat)
    seller = users(:seller)

    assert_difference -> { seller.notifications.where(kind: "new_message").count }, 1 do
      post conversation_messages_url(conversation), params: {
        message: { body: "Can you ship to NYC?" }
      }
    end

    note = seller.notifications.where(kind: "new_message").order(:id).last
    assert_equal users(:buyer), note.actor
    assert_match(/New message|replied/, note.title)
    assert_equal conversation_path(conversation), note.url
  end

  test "cannot reply when the other party is banned" do
    Users::Ban.call(user: users(:seller), by: users(:admin))
    sign_in_as users(:buyer)

    assert_no_difference "Message.count" do
      post conversation_messages_url(conversations(:wand_chat)), params: {
        message: { body: "Are you there?" }
      }
    end

    assert_redirected_to conversation_url(conversations(:wand_chat))
    assert_match(/no longer active/i, flash[:alert].to_s)
  end
end
