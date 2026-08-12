class RatingsController < ApplicationController
  before_action :set_order
  before_action :require_buyer!

  def create
    if @order.rating.present?
      redirect_to order_path(@order), notice: "You’ve already rated this order."
      return
    end

    unless @order.paid?
      redirect_to order_path(@order), alert: "You can rate after the sale is paid."
      return
    end

    @rating = @order.build_rating(
      listing: @order.listing,
      buyer: Current.user,
      seller: @order.seller,
      score: rating_params[:score]
    )

    if @rating.save
      redirect_to order_path(@order), notice: "Thanks for your rating!"
    else
      redirect_to order_path(@order), alert: @rating.errors.full_messages.to_sentence.presence || "Couldn’t save rating."
    end
  end

  private

  def set_order
    @order = Order.find(params[:order_id])
  end

  def require_buyer!
    return if @order.buyer_id == Current.user.id

    redirect_to root_path, alert: "Only the buyer can leave a rating."
  end

  def rating_params
    params.require(:rating).permit(:score)
  end
end
