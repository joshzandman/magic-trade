require "test_helper"

class ListingMailerTest < ActionMailer::TestCase
  test "approved" do
    listing = listings(:draft_item)
    email = ListingMailer.approved(listing)

    assert_emails 1 do
      email.deliver_now
    end

    assert_equal [ listing.user.email_address ], email.to
    assert_equal "Your listing is live: “#{listing.title}”", email.subject
    assert_match listing.title, email.body.encoded
    assert_match listing.user.display_name, email.body.encoded
    assert_match "/listings/#{listing.to_param}", email.body.encoded
  end
end
