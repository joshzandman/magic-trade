require "test_helper"

class ListingTest < ActiveSupport::TestCase
  test "conditions only allow like_new good poor" do
    listing = listings(:active_wand)
    listing.condition = "fair"
    assert_not listing.valid?
    assert_includes listing.errors[:condition], "is not included in the list"

    listing.condition = "like_new"
    assert listing.valid?
  end

  test "price bounds" do
    listing = listings(:active_wand)
    listing.price_cents = 100
    assert_not listing.valid?

    listing.price_cents = 600_000
    assert_not listing.valid?

    listing.price_cents = 2_500
    assert listing.valid?
  end

  test "sorted_by latest and price" do
    latest = Listing.active.sorted_by("latest")
    assert_equal Listing.active.newest.pluck(:id), latest.pluck(:id)

    high = Listing.active.sorted_by("price_desc").first
    low = Listing.active.sorted_by("price_asc").first
    assert_equal listings(:expensive_deck), high
    assert_equal listings(:cheap_silks), low
  end

  test "price_dollars setter" do
    listing = listings(:active_wand)
    listing.price_dollars = "42.50"
    assert_equal 4250, listing.price_cents
  end

  test "notifies followers when published" do
    listing = listings(:draft_item)
    assert_difference -> { users(:buyer).notifications.where(kind: "new_listing").count }, 1 do
      listing.update!(status: "active")
    end
  end

  test "does not notify when staying active" do
    listing = listings(:active_wand)
    assert_no_difference -> { Notification.where(kind: "new_listing").count } do
      listing.update!(title: "Used ebony wand (updated)")
    end
  end
end
