require "test_helper"

class Orders::MarkRefundedTest < ActiveSupport::TestCase
  test "marks a paid order refunded and decrements seller sales" do
    order = orders(:paid_sale)
    seller = order.seller
    prior_sales = seller.completed_sales_count

    assert_difference -> { Notification.where(notifiable: order, kind: "system").count }, 2 do
      Orders::MarkRefunded.call(order)
    end

    assert order.reload.refunded?
    assert_equal [ prior_sales - 1, 0 ].max, seller.reload.completed_sales_count
    assert_equal "sold", order.listing.reload.status
  end

  test "is idempotent when already refunded" do
    order = orders(:paid_sale)
    Orders::MarkRefunded.call(order)
    seller_count = order.seller.reload.completed_sales_count

    assert_no_difference -> { Notification.where(notifiable: order).count } do
      result = Orders::MarkRefunded.call(order.reload)
      assert result.refunded?
    end
    assert_equal seller_count, order.seller.reload.completed_sales_count
  end

  test "does not refund an open checkout" do
    order = orders(:open_checkout)

    Orders::MarkRefunded.call(order)
    assert order.reload.open?
  end
end
