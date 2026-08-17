require "test_helper"

class OfferTest < ActiveSupport::TestCase
  setup do
    @listing = listings(:cheap_silks)
    @buyer = users(:buyer)
    @seller = @listing.user
  end

  test "buyer can create a pending offer" do
    offer = Offer.create!(
      listing: @listing,
      buyer: @buyer,
      seller: @seller,
      amount_cents: @listing.price_cents - 200,
      last_offered_by: "buyer"
    )

    assert offer.pending?
    assert offer.awaiting?(@seller)
    assert_not offer.awaiting?(@buyer)
  end

  test "rejects offer on own listing" do
    offer = Offer.new(
      listing: listings(:active_wand),
      buyer: users(:seller),
      seller: users(:seller),
      amount_cents: 1000
    )
    assert_not offer.valid?
  end

  test "one open offer per buyer" do
    Offer.create!(
      listing: @listing,
      buyer: @buyer,
      seller: @seller,
      amount_cents: @listing.price_cents - 100,
      last_offered_by: "buyer"
    )

    dup = Offer.new(
      listing: @listing,
      buyer: @buyer,
      seller: @seller,
      amount_cents: @listing.price_cents - 200,
      last_offered_by: "buyer"
    )
    assert_not dup.valid?
    assert_includes dup.errors[:base].join, "already have an open offer"
  end

  test "seller accept then buyer can checkout at offer price plus shipping" do
    @listing.update!(shipping_cents: 500)
    offer = Offer.create!(
      listing: @listing,
      buyer: @buyer,
      seller: @seller,
      amount_cents: @listing.price_cents - 300,
      last_offered_by: "buyer"
    )

    offer.accept!(@seller)
    assert offer.accepted?
    assert @buyer.notifications.where(kind: "offer_accepted").exists?

    intent = Orders::CreateCheckout.call(
      listing: @listing,
      buyer: @buyer,
      tos_accepted: true,
      offer: offer
    )[:intent]

    assert_equal offer.amount_cents + 500, intent.amount_cents
    assert_equal offer.id, intent.offer_id
  end

  test "counter flips whose turn it is" do
    offer = Offer.create!(
      listing: @listing,
      buyer: @buyer,
      seller: @seller,
      amount_cents: @listing.price_cents - 400,
      last_offered_by: "buyer"
    )

    offer.counter!(@seller, ((@listing.price_cents - 100) / 100.0).to_s)
    assert offer.pending?
    assert_equal "seller", offer.last_offered_by
    assert offer.awaiting?(@buyer)
    assert @buyer.notifications.where(kind: "offer_countered").exists?
  end
end
