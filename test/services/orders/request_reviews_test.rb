require "test_helper"

class Orders::RequestReviewsTest < ActiveSupport::TestCase
  include ActionMailer::TestHelper

  test "asks unrated buyers for a review" do
    order = orders(:paid_sale)

    assert_difference -> { order.buyer.notifications.where(kind: "review_request").count }, 1 do
      assert_enqueued_email_with OrderMailer, :review_request, args: [ order ] do
        assert_equal 1, Orders::RequestReviews.call(order.seller)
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
        assert_equal 0, Orders::RequestReviews.call(order.seller)
      end
    end
  end

  test "skips sales newer than four days" do
    order = orders(:paid_sale)
    order.update!(paid_at: 2.days.ago)

    assert_no_difference -> { Notification.where(kind: "review_request").count } do
      assert_no_enqueued_emails do
        assert_equal 0, Orders::RequestReviews.call(order.seller)
      end
    end
  end

  test "never asks the same listing again" do
    order = orders(:paid_sale)
    assert_equal 1, Orders::RequestReviews.call(order.seller)
    order.update!(review_requested_at: 8.days.ago)

    assert_no_difference -> { Notification.where(kind: "review_request").count } do
      assert_no_enqueued_emails do
        assert_equal 0, Orders::RequestReviews.call(order.seller)
      end
    end
  end

  test "does not email a new buyer of a listing that was already asked" do
    asked = orders(:paid_sale)
    assert_equal 1, Orders::RequestReviews.call(asked.seller)

    asked.update!(status: "refunded")
    Order.create!(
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
        assert_equal 0, Orders::RequestReviews.call(asked.seller)
      end
    end
  end

  test "does not re-email an asked buyer when requesting a different listing" do
    asked = orders(:paid_sale)
    assert_equal 1, Orders::RequestReviews.call(asked.seller)

    fresh = Order.create!(
      listing: listings(:expensive_deck),
      buyer: users(:other_seller),
      seller: asked.seller,
      amount_cents: listings(:expensive_deck).price_cents,
      currency: "USD",
      status: "paid",
      paid_at: 5.days.ago,
      tos_accepted_at: 5.days.ago,
      **valid_ship_to
    )

    assert_no_difference -> { asked.buyer.notifications.where(kind: "review_request").count } do
      assert_difference -> { fresh.buyer.notifications.where(kind: "review_request").count }, 1 do
        assert_enqueued_email_with OrderMailer, :review_request, args: [ fresh ] do
          assert_equal 1, Orders::RequestReviews.call(asked.seller)
        end
      end
    end
  end

  test "skips inactive buyers" do
    order = orders(:paid_sale)
    order.buyer.update!(banned_at: Time.current)

    assert_no_difference -> { Notification.where(kind: "review_request").count } do
      assert_no_enqueued_emails do
        assert_equal 0, Orders::RequestReviews.call(order.seller)
      end
    end
  end
end
