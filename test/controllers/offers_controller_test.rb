require "test_helper"

class OffersControllerTest < ActionDispatch::IntegrationTest
  test "buyer can send an offer" do
    sign_in_as users(:buyer)
    listing = listings(:cheap_silks)

    assert_difference "Offer.count", 1 do
      post listing_offers_url(listing), params: { offer: { amount_dollars: "8.00" } }
    end

    offer = Offer.order(:id).last
    assert_redirected_to offer_url(offer)
    assert_equal users(:buyer), offer.buyer
    assert_equal 800, offer.amount_cents
    assert users(:other_seller).notifications.where(kind: "new_offer").exists?
    assert LiveEvent.exists?(kind: "offer", actor: users(:buyer))
  end

  test "seller can accept an offer" do
    listing = listings(:cheap_silks)
    offer = Offer.create!(
      listing: listing,
      buyer: users(:buyer),
      seller: listing.user,
      amount_cents: listing.price_cents - 100,
      last_offered_by: "buyer"
    )

    sign_in_as listing.user
    post accept_offer_url(offer)
    assert_redirected_to offer_url(offer)
    assert offer.reload.accepted?
  end

  test "buyer outside the United States cannot send an offer" do
    sign_in_as users(:buyer)
    listing = listings(:cheap_silks)

    %w[GB CA AU].each do |country|
      assert_no_difference "Offer.count" do
        post listing_offers_url(listing), params: { offer: { amount_dollars: "8.00" } }, headers: geo_headers(country)
      end
      assert_redirected_to listing_url(listing), "expected #{country} offer to be blocked"
      assert_match(/United States/, flash[:alert])
    end
  end

  test "guest cannot create an offer" do
    post listing_offers_url(listings(:cheap_silks)), params: { offer: { amount_dollars: "5.00" } }
    assert_redirected_to new_session_url
  end
end
