require "test_helper"

class Orders::MarkPaidTest < ActiveSupport::TestCase
  test "marks order paid and listing sold" do
    order = orders(:open_checkout)
    listing = order.listing
    seller = order.seller
    prior_sales = seller.completed_sales_count

    assert_difference -> { seller.notifications.where(kind: "order_paid").count }, 1 do
      Orders::MarkPaid.call(order, paypal_capture_id: "CAP-TEST-1")
    end

    order.reload
    listing.reload
    seller.reload

    assert order.paid?
    assert_equal "CAP-TEST-1", order.paypal_capture_id
    assert order.paid_at.present?
    assert_equal "sold", listing.status
    assert_equal prior_sales + 1, seller.completed_sales_count
    assert LiveEvent.exists?(kind: "sale", actor: order.buyer)
  end

  test "clears featured when the listing is sold" do
    order = orders(:open_checkout)
    order.listing.update!(featured: true)

    Orders::MarkPaid.call(order, paypal_capture_id: "CAP-FEATURED")

    listing = order.listing.reload
    assert_equal "sold", listing.status
    assert_not listing.featured?
  end

  test "is idempotent when already paid" do
    order = orders(:paid_sale)
    assert_no_difference -> { order.seller.reload.completed_sales_count } do
      result = Orders::MarkPaid.call(order)
      assert result.paid?
    end
  end

  test "cancels other open orders for same listing" do
    listing = listings(:expensive_deck)
    buyer = users(:buyer)
    other = users(:admin)

    first = Order.create!(
      listing: listing,
      buyer: buyer,
      seller: listing.user,
      amount_cents: listing.price_cents,
      currency: "USD",
      status: "open",
      tos_accepted_at: Time.current,
      **valid_ship_to
    )
    second = Order.create!(
      listing: listing,
      buyer: other,
      seller: listing.user,
      amount_cents: listing.price_cents,
      currency: "USD",
      status: "open",
      tos_accepted_at: Time.current,
      **valid_ship_to.merge(ship_to_name: "Admin User")
    )

    Orders::MarkPaid.call(first, paypal_capture_id: "CAP-1")
    assert first.reload.paid?
    assert_equal "cancelled", second.reload.status
    assert_equal "sold", listing.reload.status
  end
end
