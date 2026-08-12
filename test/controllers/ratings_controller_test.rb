require "test_helper"

class RatingsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @order = orders(:paid_sale)
    @buyer = users(:buyer)
    @seller = users(:seller)
  end

  test "buyer can rate after paid sale" do
    sign_in_as @buyer

    assert_difference "Rating.count", 1 do
      post order_rating_url(@order), params: { rating: { score: 5 } }
    end

    assert_redirected_to order_url(@order)
    rating = Rating.order(:id).last
    assert_equal 5, rating.score
    assert_equal @buyer, rating.buyer
    assert_equal @seller, rating.seller
  end

  test "seller cannot rate" do
    sign_in_as @seller

    assert_no_difference "Rating.count" do
      post order_rating_url(@order), params: { rating: { score: 5 } }
    end
    assert_redirected_to root_url
  end

  test "cannot rate unpaid order" do
    sign_in_as @buyer

    assert_no_difference "Rating.count" do
      post order_rating_url(orders(:open_checkout)), params: { rating: { score: 5 } }
    end
    assert_redirected_to order_url(orders(:open_checkout))
  end

  test "order show shows rating controls for buyer" do
    sign_in_as @buyer
    get order_url(@order)
    assert_response :success
    assert_match "Rate this seller", response.body
    assert_match order_rating_path(@order), response.body
  end

  test "order show shows submitted score" do
    Rating.create!(
      order: @order,
      listing: @order.listing,
      buyer: @buyer,
      seller: @seller,
      score: 4
    )
    sign_in_as @buyer
    get order_url(@order)
    assert_match "You rated 4/5", response.body
  end

  test "seller profile shows stars next to name when rated" do
    Rating.create!(
      order: @order,
      listing: @order.listing,
      buyer: @buyer,
      seller: @seller,
      score: 5
    )

    get user_url(@seller)
    assert_response :success
    assert_select "h1", text: @seller.display_name
    # Average + count rendered beside the name
    assert_match(/\b5\.0\b/, response.body)
    assert_match("(1)", response.body)
    assert_match "★", response.body
  end

  test "seller profile hides stars when no ratings" do
    get user_url(@seller)
    assert_response :success
    assert_select "h1", text: @seller.display_name
    assert_no_match(/\b5\.0\b/, response.body)
    assert_no_match("(1)", response.body)
  end
end

