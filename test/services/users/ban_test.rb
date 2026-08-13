require "test_helper"

class Users::BanTest < ActiveSupport::TestCase
  test "bans a member and removes marketplace content" do
    seller = users(:seller)
    listing = listings(:active_wand)
    draft = listings(:draft_item)
    sold = listings(:sold_item)

    Users::Ban.call(user: seller, by: users(:admin))

    seller.reload
    assert seller.banned?
    assert_equal "removed", listing.reload.status
    assert_equal "removed", draft.reload.status
    assert_equal "sold", sold.reload.status
    assert_equal 0, seller.sessions.count
  end

  test "cancels open offers from or to the banned user" do
    listing = listings(:cheap_silks)
    offer = Offer.create!(
      listing: listing,
      buyer: users(:buyer),
      seller: listing.user,
      amount_cents: 1500,
      status: "pending",
      last_offered_by: "buyer"
    )

    Users::Ban.call(user: users(:buyer), by: users(:admin))

    assert_equal "cancelled", offer.reload.status
  end

  test "cannot ban an admin" do
    error = assert_raises(Users::Ban::Error) do
      Users::Ban.call(user: users(:admin), by: users(:admin))
    end
    assert_match(/can’t ban/i, error.message)
    assert_not users(:admin).reload.banned?
  end

  test "cannot ban yourself" do
    member = users(:seller)
    member.update_column(:role, "admin")

    error = assert_raises(Users::Ban::Error) do
      Users::Ban.call(user: member, by: member)
    end
    assert_match(/can’t ban/i, error.message)
  end

  test "is idempotent when already banned" do
    seller = users(:seller)
    Users::Ban.call(user: seller, by: users(:admin))
    banned_at = seller.reload.banned_at

    Users::Ban.call(user: seller.reload, by: users(:admin))
    assert_equal banned_at.to_i, seller.reload.banned_at.to_i
  end
end
