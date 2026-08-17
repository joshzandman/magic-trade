require "test_helper"

class MessageMailerTest < ActionMailer::TestCase
  test "unread" do
    message = messages(:buyer_hello)
    email = MessageMailer.unread(message)

    assert_emails 1 do
      email.deliver_now
    end

    assert_equal [ users(:seller).email_address ], email.to
    assert_match users(:buyer).display_name, email.subject
    assert_match "MagicShire", email.subject
    assert_match "wand still available", email.body.encoded
    assert_match listings(:active_wand).title, email.body.encoded
    assert_match "/conversations/#{message.conversation_id}", email.body.encoded
  end
end
