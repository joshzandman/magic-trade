require "test_helper"

class ListingViewTest < ActiveSupport::TestCase
  test "requires a visitor key unique to the listing" do
    listing = listings(:active_wand)
    listing.listing_views.create!(visitor_key: "guest-a")

    duplicate = listing.listing_views.new(visitor_key: "guest-a")
    assert_not duplicate.valid?
    assert_includes duplicate.errors[:visitor_key], "has already been taken"

    other = listings(:cheap_silks).listing_views.new(visitor_key: "guest-a")
    assert other.valid?
  end

  test "rejects a blank visitor key" do
    view = listings(:active_wand).listing_views.new(visitor_key: "")
    assert_not view.valid?
    assert_includes view.errors[:visitor_key], "can't be blank"
  end
end
