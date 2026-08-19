require "test_helper"

class Orders::RequestReviewTest < ActiveSupport::TestCase
  include ActionMailer::TestHelper

  test "asks an unrated buyer for a review" do
    order = orders(:paid_sale)

    assert_difference -> { order.buyer.notifications.where(kind: "review_request").count }, 1 do
      assert_enqueued_email_with OrderMailer, :review_request, args: [ order ] do
        assert Orders::RequestReview.call(order, by: order.seller)
      end
    end

    order.reload
    assert order.review_requested_at.present?
    note = order.buyer.notifications.where(kind: "review_request").last
    assert_match order.listing.title, note.title
    assert_equal "/orders/#{order.id}", note.url
  end

  test "skips orders that already have a rating" do
    order = orders(:paid_sale)
    Rating.create!(
      order: order,
      listing: order.listing,
      buyer: order.buyer,
      seller: order.seller,
      score: 5
    )

    assert_no_difference -> { Notification.where(kind: "review_request").count } do
      assert_no_enqueued_emails do
        assert_not Orders::RequestReview.call(order, by: order.seller)
      end
    end
  end

  test "skips sales newer than four days" do
    order = orders(:paid_sale)
    order.update!(paid_at: 2.days.ago)

    assert_no_difference -> { Notification.where(kind: "review_request").count } do
      assert_no_enqueued_emails do
        assert_not Orders::RequestReview.call(order, by: order.seller)
      end
    end
  end

  test "never asks the same listing again" do
    order = orders(:paid_sale)
    assert Orders::RequestReview.call(order, by: order.seller)
    order.update!(review_requested_at: 8.days.ago)

    assert_no_difference -> { Notification.where(kind: "review_request").count } do
      assert_no_enqueued_emails do
        assert_not Orders::RequestReview.call(order, by: order.seller)
      end
    end
  end

  test "does not email a new buyer of a listing that was already asked" do
    asked = orders(:paid_sale)
    assert Orders::RequestReview.call(asked, by: asked.seller)

    asked.update!(status: "refunded")
    fresh = Order.create!(
      listing: asked.listing,
      buyer: users(:other_seller),
      seller: asked.seller,
      amount_cents: asked.listing.price_cents,
      currency: "USD",
      status: "paid",
      paid_at: 5.days.ago,
      tos_accepted_at: 5.days.ago,
      **valid_ship_to.merge(ship_to_name: "Other Seller")
    )

    assert_no_difference -> { Notification.where(kind: "review_request").count } do
      assert_no_enqueued_emails do
        assert_not Orders::RequestReview.call(fresh, by: asked.seller)
      end
    end
  end

  test "buyer cannot request a review" do
    order = orders(:paid_sale)

    assert_no_difference -> { Notification.where(kind: "review_request").count } do
      assert_no_enqueued_emails do
        assert_not Orders::RequestReview.call(order, by: order.buyer)
      end
    end
  end

  test "skips inactive buyers" do
    order = orders(:paid_sale)
    order.buyer.update!(banned_at: Time.current)

    assert_no_difference -> { Notification.where(kind: "review_request").count } do
      assert_no_enqueued_emails do
        assert_not Orders::RequestReview.call(order, by: order.seller)
      end
    end
  end
end
