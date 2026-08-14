require "test_helper"

class Orders::CreateCheckoutTest < ActiveSupport::TestCase
  setup do
    @seller = users(:other_seller)
    @buyer = users(:buyer)
    @listing = listings(:cheap_silks)
  end

  test "creates open order and keeps listing active" do
    result = nil
    assert_difference "Order.count", 1 do
      result = Orders::CreateCheckout.call(
        listing: @listing,
        buyer: @buyer,
        buyer_notes: "Ship to me",
        tos_accepted: true
      )
    end

    order = result[:order]
    assert order.open?
    assert_equal @buyer, order.buyer
    assert_equal @seller, order.seller
    assert_equal @listing.price_cents, order.amount_cents
    assert_equal 0, order.shipping_cents
    assert_equal "active", @listing.reload.status
    assert order.paypal_order_id.present?
    assert result[:approve_url].present?
  end

  test "adds listing shipping fee to the paypal total" do
    @listing.update!(shipping_cents: 800)

    order = Orders::CreateCheckout.call(
      listing: @listing,
      buyer: @buyer,
      tos_accepted: true
    )[:order]

    assert_equal 800, order.shipping_cents
    assert_equal @listing.price_cents + 800, order.amount_cents
    assert_equal "US", order.ship_to_country
  end

  test "locks shipping to the buyer profile country" do
    @listing.update!(shipping_us_cents: 800, shipping_ca_cents: 2200)
    assert_equal "US", @buyer.country_code

    order = Orders::CreateCheckout.call(
      listing: @listing,
      buyer: @buyer,
      tos_accepted: true,
      country_code: "US",
      ship_to: "CA"
    )[:order]

    assert_equal 800, order.shipping_cents
    assert_equal "US", order.ship_to_country
    assert_equal @listing.price_cents + 800, order.amount_cents
  end

  test "buyer without a country can pick Canada shipping" do
    @listing.update!(shipping_us_cents: 800, shipping_ca_cents: 2200)
    @buyer.update!(country_code: nil)

    order = Orders::CreateCheckout.call(
      listing: @listing,
      buyer: @buyer,
      tos_accepted: true,
      country_code: "US",
      ship_to: "CA"
    )[:order]

    assert_equal 2200, order.shipping_cents
    assert_equal "CA", order.ship_to_country
  end

  test "rejects own listing" do
    error = assert_raises Orders::CreateCheckout::Error do
      Orders::CreateCheckout.call(
        listing: listings(:active_wand),
        buyer: users(:seller),
        tos_accepted: true
      )
    end
    assert_match(/own listing/i, error.message)
  end

  test "requires tos" do
    error = assert_raises Orders::CreateCheckout::Error do
      Orders::CreateCheckout.call(
        listing: @listing,
        buyer: @buyer,
        tos_accepted: false
      )
    end
    assert_match(/terms/i, error.message)
  end

  test "rejects buyers outside the US and Canada" do
    error = assert_raises Orders::CreateCheckout::Error do
      Orders::CreateCheckout.call(
        listing: @listing,
        buyer: @buyer,
        tos_accepted: true,
        country_code: "GB"
      )
    end
    assert_match(/United States and Canada/, error.message)
  end

  test "allows a US buyer country code" do
    result = Orders::CreateCheckout.call(
      listing: @listing,
      buyer: @buyer,
      tos_accepted: true,
      country_code: "US"
    )
    assert result[:order].open?
  end

  test "requires active listing" do
    error = assert_raises Orders::CreateCheckout::Error do
      Orders::CreateCheckout.call(
        listing: listings(:sold_item),
        buyer: @buyer,
        tos_accepted: true
      )
    end
    assert_match(/not available/i, error.message)
  end
end
