require "test_helper"

class RatingTest < ActiveSupport::TestCase
  setup do
    @order = orders(:paid_sale)
    @buyer = users(:buyer)
    @seller = users(:seller)
  end

  test "buyer can rate a paid order" do
    rating = Rating.new(
      order: @order,
      listing: @order.listing,
      buyer: @buyer,
      seller: @seller,
      score: 5
    )
    assert rating.valid?
    assert rating.save
  end

  test "score must be 1 through 5" do
    rating = Rating.new(
      order: @order,
      listing: @order.listing,
      buyer: @buyer,
      seller: @seller,
      score: 0
    )
    assert_not rating.valid?
  end

  test "one rating per order" do
    Rating.create!(
      order: @order,
      listing: @order.listing,
      buyer: @buyer,
      seller: @seller,
      score: 4
    )

    dup = Rating.new(
      order: @order,
      listing: @order.listing,
      buyer: @buyer,
      seller: @seller,
      score: 5
    )
    assert_not dup.valid?
  end

  test "cannot rate unpaid order" do
    order = orders(:open_checkout)
    rating = Rating.new(
      order: order,
      listing: order.listing,
      buyer: order.buyer,
      seller: order.seller,
      score: 5
    )
    assert_not rating.valid?
    assert_match(/paid/i, rating.errors[:order].to_sentence)
  end

  test "average and count for seller" do
    Rating.create!(
      order: @order,
      listing: @order.listing,
      buyer: @buyer,
      seller: @seller,
      score: 4
    )
    assert_equal 4.0, @seller.average_rating
    assert_equal 1, @seller.ratings_count
  end
end
