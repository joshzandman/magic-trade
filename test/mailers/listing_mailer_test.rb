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

  test "rejected includes the admin message" do
    listing = listings(:draft_item)
    email = ListingMailer.rejected(listing, reason: "Add a photo of the gimmick.")

    assert_emails 1 do
      email.deliver_now
    end

    assert_equal [ listing.user.email_address ], email.to
    assert_equal "Your listing needs changes: “#{listing.title}”", email.subject
    assert_match listing.title, email.body.encoded
    assert_match "Add a photo of the gimmick.", email.body.encoded
    assert_match "/listings/#{listing.to_param}/edit", email.body.encoded
  end

  test "returned_to_draft includes the admin message" do
    listing = listings(:active_wand)
    email = ListingMailer.returned_to_draft(listing, reason: "Please use your own photos.")

    assert_emails 1 do
      email.deliver_now
    end

    assert_equal [ listing.user.email_address ], email.to
    assert_equal "Your listing was returned to draft: “#{listing.title}”", email.subject
    assert_match listing.title, email.body.encoded
    assert_match "Please use your own photos.", email.body.encoded
    assert_match "/listings/#{listing.to_param}/edit", email.body.encoded
  end
end
