require "test_helper"

class Orders::MarkShippedTest < ActiveSupport::TestCase
  include ActionMailer::TestHelper

  test "marks a paid order shipped and notifies the buyer" do
    order = orders(:paid_sale)

    assert_difference -> { order.buyer.notifications.where(kind: "order_shipped").count }, 1 do
      assert_enqueued_email_with OrderMailer, :order_shipped_buyer, args: [ order ] do
        Orders::MarkShipped.call(order, tracking_number: "9400111899223")
      end
    end

    order.reload
    assert order.shipped?
    assert_equal "9400111899223", order.tracking_number
    assert order.shipped_at.present?
  end

  test "second call updates tracking without another notification" do
    order = orders(:paid_sale)
    Orders::MarkShipped.call(order, tracking_number: "FIRST")
    shipped_at = order.reload.shipped_at

    assert_no_difference -> { Notification.where(kind: "order_shipped", notifiable: order).count } do
      assert_no_enqueued_emails do
        Orders::MarkShipped.call(order, tracking_number: "SECOND")
      end
    end

    order.reload
    assert_equal "SECOND", order.tracking_number
    assert_equal shipped_at.to_i, order.shipped_at.to_i
  end

  test "cannot mark an open checkout shipped" do
    error = assert_raises Orders::MarkShipped::Error do
      Orders::MarkShipped.call(orders(:open_checkout))
    end
    assert_match(/paid/i, error.message)
    assert_not orders(:open_checkout).reload.shipped?
  end
end
