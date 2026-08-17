require "test_helper"

class SupportMessagesControllerTest < ActionDispatch::IntegrationTest
  test "guest cannot send a support message" do
    assert_no_difference "SupportMessage.count" do
      post support_messages_url, params: { support_message: { body: "Help" } }
    end
    assert_redirected_to new_session_url
  end

  test "member can start a support chat" do
    sign_in_as users(:buyer)

    assert_difference [ "SupportThread.count", "SupportMessage.count" ], 1 do
      post support_messages_url, params: { support_message: { body: "I need help with a refund" } }
    end

    assert_redirected_to support_url
    thread = users(:buyer).reload.support_thread
    assert_equal "open", thread.status
    assert_equal "I need help with a refund", thread.support_messages.last.body
    assert users(:admin).notifications.where(kind: "support_message").exists?
  end

  test "empty body is rejected" do
    sign_in_as users(:buyer)

    assert_no_difference "SupportMessage.count" do
      post support_messages_url, params: { support_message: { body: "   " } }
    end

    assert_response :unprocessable_entity
  end

  test "admin cannot use the member compose path" do
    sign_in_as users(:admin)

    assert_no_difference "SupportMessage.count" do
      post support_messages_url, params: { support_message: { body: "Nope" } }
    end

    assert_redirected_to admin_support_threads_url
  end

  test "turbo stream resets the form" do
    sign_in_as users(:buyer)

    post support_messages_url,
         params: { support_message: { body: "Can someone look at my listing?" } },
         as: :turbo_stream

    assert_response :success
    assert_match "new_support_message", response.body
  end

  test "turbo stream reply includes the new message" do
    buyer = users(:buyer)
    thread = SupportThread.find_or_create_for!(buyer)
    SupportMessage.create!(support_thread: thread, user: buyer, body: "Need help")

    sign_in_as buyer
    post support_messages_url,
         params: { support_message: { body: "Still stuck on this" } },
         as: :turbo_stream

    assert_response :success
    assert_match "Still stuck on this", response.body
    assert_match "support_messages", response.body
  end

  test "replying to a done chat immediately shows Open" do
    buyer = users(:buyer)
    thread = SupportThread.find_or_create_for!(buyer)
    SupportMessage.create!(support_thread: thread, user: buyer, body: "Need help")
    thread.resolve!(users(:admin))

    sign_in_as buyer
    post support_messages_url,
         params: { support_message: { body: "Still stuck on this" } },
         as: :turbo_stream

    assert_response :success
    assert thread.reload.open?
    assert_match "Open", response.body
    assert_no_match "This chat is closed", response.body
    assert_no_match "Reply to open it back up", response.body
  end
end
