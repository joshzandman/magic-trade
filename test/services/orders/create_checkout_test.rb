require "test_helper"

class Orders::CreateCheckoutTest < ActiveSupport::TestCase
  setup do
    @seller = users(:other_seller)
    @buyer = users(:buyer)
    @listing = listings(:cheap_silks)
  end

  test "starts paypal without saving an order and keeps listing active" do
    result = nil
    assert_no_difference "Order.count" do
      result = Orders::CreateCheckout.call(
        listing: @listing,
        buyer: @buyer,
        buyer_notes: "Ship to me",
        tos_accepted: true
      )
    end

    intent = result[:intent]
    assert_equal @buyer.id, intent.buyer_id
    assert_equal @listing.id, intent.listing_id
    assert_equal @listing.price_cents, intent.amount_cents
    assert_equal 0, intent.shipping_cents
    assert_equal "active", @listing.reload.status
    assert intent.paypal_order_id.present?
    assert result[:approve_url].present?
    assert_match %r{/checkout/mock\?paypal_return=}, result[:approve_url]
  end

  test "adds listing shipping fee to the paypal total" do
    @listing.update!(shipping_cents: 800)

    intent = Orders::CreateCheckout.call(
      listing: @listing,
      buyer: @buyer,
      tos_accepted: true
    )[:intent]

    assert_equal 800, intent.shipping_cents
    assert_equal @listing.price_cents + 800, intent.amount_cents
  end

  test "ignores a requested Canada ship-to and charges the flat fee" do
    @listing.update!(shipping_dollars: "8.00")

    intent = Orders::CreateCheckout.call(
      listing: @listing,
      buyer: @buyer,
      tos_accepted: true,
      country_code: "US",
      ship_to: "CA"
    )[:intent]

    assert_equal 800, intent.shipping_cents
    assert_equal @listing.price_cents + 800, intent.amount_cents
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

  test "rejects buyers outside the United States" do
    %w[GB CA AU].each do |country|
      error = assert_raises Orders::CreateCheckout::Error, "expected #{country} to be rejected" do
        Orders::CreateCheckout.call(
          listing: @listing,
          buyer: @buyer,
          tos_accepted: true,
          country_code: country
        )
      end
      assert_match(/United States/, error.message)
      assert_no_match(/Canada/, error.message)
    end
  end

  test "allows a US buyer country code" do
    assert_no_difference "Order.count" do
      result = Orders::CreateCheckout.call(
        listing: @listing,
        buyer: @buyer,
        tos_accepted: true,
        country_code: "US"
      )
      assert result[:intent].paypal_order_id.present?
    end
  end

  test "snapshots the shipping address onto the order" do
    intent = Orders::CreateCheckout.call(
      listing: @listing,
      buyer: @buyer,
      tos_accepted: true,
      address: valid_ship_to.merge(ship_to_line1: "500 Congress Ave"),
      save_address: true
    )[:intent]

    assert_equal "500 Congress Ave", intent.ship_to_line1
    assert_equal "Austin", intent.ship_to_city
    assert_equal "TX", intent.ship_to_state
    assert_equal "500 Congress Ave", @buyer.reload.ship_to_line1
  end

  test "rejects checkout without a shipping address" do
    @buyer.update_columns(
      ship_to_name: nil, ship_to_line1: nil, ship_to_city: nil,
      ship_to_state: nil, ship_to_postal_code: nil
    )

    error = assert_raises Orders::CreateCheckout::Error do
      Orders::CreateCheckout.call(
        listing: @listing,
        buyer: @buyer,
        tos_accepted: true,
        address: {}
      )
    end
    assert_match(/blank|address|ZIP|state|phone|name/i, error.message)
  end

  test "later profile edits do not change an existing order address" do
    intent = Orders::CreateCheckout.call(
      listing: @listing,
      buyer: @buyer,
      tos_accepted: true,
      address: valid_ship_to
    )[:intent]

    @buyer.update!(ship_to_line1: "999 New St")
    order = Orders::RecordPaid.call(
      intent: intent,
      paypal_order_id: intent.paypal_order_id,
      paypal_capture_id: "CAP-SNAPSHOT"
    )
    assert_equal "123 Oak St", order.reload.ship_to_line1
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
