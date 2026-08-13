require "test_helper"

class OrderTest < ActiveSupport::TestCase
  test "paid scope and totals" do
    assert_equal 1, Order.paid.count
    assert_equal 5000, Order.total_paid_cents
    assert_in_delta 50.0, Order.total_paid_dollars, 0.001
  end

  test "open?" do
    assert orders(:open_checkout).open?
    assert_not orders(:paid_sale).open?
    assert orders(:paid_sale).paid?
    assert_not orders(:paid_sale).refunded?
  end

  test "recorded scope includes paid and refunded" do
    order = orders(:paid_sale)
    assert_includes Order.recorded, order
    order.update!(status: "refunded")
    assert_includes Order.recorded, order.reload
    assert_not_includes Order.recorded, orders(:open_checkout)
  end

  test "status validation" do
    order = orders(:open_checkout)
    order.status = "pending_payment"
    assert_not order.valid?
  end
end
