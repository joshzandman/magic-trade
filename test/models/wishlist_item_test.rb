require "test_helper"

class WishlistItemTest < ActiveSupport::TestCase
  test "cannot wishlist own listing" do
    item = WishlistItem.new(user: users(:seller), listing: listings(:active_wand))
    assert_not item.valid?
    assert_includes item.errors[:listing], "can't be your own listing"
  end

  test "unique user listing pair" do
    assert_raises ActiveRecord::RecordInvalid do
      WishlistItem.create!(user: users(:buyer), listing: listings(:expensive_deck))
    end
  end
end
