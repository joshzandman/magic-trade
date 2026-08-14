require "test_helper"

class AdminMailerTest < ActionMailer::TestCase
  test "pending_approval" do
    listing = listings(:draft_item)
    email = AdminMailer.pending_approval(listing, to: "josh@example.com")

    assert_emails 1 do
      email.deliver_now
    end

    assert_equal [ "josh@example.com" ], email.to
    assert_equal "Pending approval: “#{listing.title}”", email.subject
    assert_match listing.title, email.body.encoded
    assert_match listing.user.display_name, email.body.encoded
    assert_match "/admin", email.body.encoded
    assert_match "/listings/#{listing.to_param}", email.body.encoded
  end

  test "smtp_test" do
    email = AdminMailer.smtp_test(to: "josh@example.com")
    assert_equal [ "josh@example.com" ], email.to
    assert_equal "MagicShire SMTP test", email.subject
    assert_match "outbound email is working", email.body.encoded
  end
end
