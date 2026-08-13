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
    assert_match "/listings/#{listing.id}", email.body.encoded
  end
end
