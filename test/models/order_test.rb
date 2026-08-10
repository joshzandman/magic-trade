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
  end

  test "status validation" do
    order = orders(:open_checkout)
    order.status = "pending_payment"
    assert_not order.valid?
  end
end
