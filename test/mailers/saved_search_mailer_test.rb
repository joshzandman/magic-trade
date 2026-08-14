require "test_helper"

class SavedSearchMailerTest < ActionMailer::TestCase
  test "match_found" do
    search = SavedSearch.create!(user: users(:buyer), query: "wand")
    listing = listings(:active_wand)
    email = SavedSearchMailer.match_found(search, listing)

    assert_emails 1 do
      email.deliver_now
    end

    assert_equal [ users(:buyer).email_address ], email.to
    assert_match(/ISO match/i, email.subject)
    assert_match "wand", email.subject
    assert_match listing.title, email.body.encoded
    assert_match "/listings/#{listing.to_param}", email.body.encoded
  end
end
