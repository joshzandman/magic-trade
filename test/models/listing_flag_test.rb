require "test_helper"

class ListingFlagTest < ActiveSupport::TestCase
  test "requires note" do
    flag = ListingFlag.new(listing: listings(:active_wand), user: users(:buyer), note: "")
    assert_not flag.valid?
    assert_includes flag.errors[:note], "can't be blank"
  end

  test "cannot flag own listing" do
    flag = ListingFlag.new(
      listing: listings(:active_wand),
      user: users(:seller),
      note: "Looks fine actually"
    )
    assert_not flag.valid?
    assert_match(/own listing/i, flag.errors[:base].to_sentence)
  end

  test "unique per user and listing" do
    ListingFlag.create!(
      listing: listings(:active_wand),
      user: users(:buyer),
      note: "Suspicious pricing"
    )

    dup = ListingFlag.new(
      listing: listings(:active_wand),
      user: users(:buyer),
      note: "Still suspicious"
    )
    assert_not dup.valid?
  end

  test "notifies all admins" do
    admin = users(:admin)
    assert_difference -> { admin.notifications.where(kind: "listing_flagged").count }, 1 do
      ListingFlag.create!(
        listing: listings(:active_wand),
        user: users(:buyer),
        note: "Possible counterfeit"
      )
    end

    note = admin.notifications.where(kind: "listing_flagged").order(:id).last
    assert_match "flagged", note.title.downcase
    assert_match "Possible counterfeit", note.body
    assert_equal "/listings/#{listings(:active_wand).to_param}", note.url
    assert_equal users(:buyer), note.actor
  end
end
