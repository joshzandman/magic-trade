require "test_helper"

class SavedSearchTest < ActiveSupport::TestCase
  include ActionMailer::TestHelper
  test "matches title case-insensitively" do
    search = SavedSearch.create!(user: users(:buyer), query: "  Wand  ")
    assert_equal "Wand", search.query
    assert_equal "wand", search.query_key
    assert search.matches?(listings(:active_wand))
    assert_not search.matches?(listings(:cheap_silks))
  end

  test "notifies on publish and skips the seller" do
    search = SavedSearch.create!(user: users(:buyer), query: "gimmick")
    listing = listings(:cheap_silks)
    listing.update!(title: "Pocket gimmick", status: "pending")

    assert_difference -> { users(:buyer).notifications.where(kind: "saved_search").count }, 1 do
      assert_enqueued_email_with SavedSearchMailer, :match_found, args: [ search, listing ] do
        listing.approve!(category: "other")
      end
    end

    note = users(:buyer).notifications.where(kind: "saved_search").last
    assert_includes note.title, "gimmick"
    assert_equal "/listings/#{listing.to_param}", note.url
  end

  test "follower still gets an ISO email when a watched item is listed" do
    buyer = users(:buyer)
    listing = listings(:cheap_silks)
    Follow.find_or_create_by!(follower: buyer, followed: listing.user)
    search = SavedSearch.create!(user: buyer, query: "gimmick")
    listing.update!(title: "Pocket gimmick", status: "pending")

    assert_no_difference -> { buyer.notifications.where(kind: "saved_search").count } do
      assert_enqueued_email_with SavedSearchMailer, :match_found, args: [ search, listing ] do
        listing.approve!(category: "other")
      end
    end
    assert buyer.notifications.where(kind: "new_listing").exists?
  end

  test "does not notify the listing owner" do
    search = SavedSearch.create!(user: users(:seller), query: "wand")

    assert_no_difference -> { users(:seller).notifications.where(kind: "saved_search").count } do
      search.notify_match!(listings(:active_wand))
    end
  end
end
