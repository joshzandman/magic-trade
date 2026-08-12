class OrdersController < ApplicationController
  before_action :set_order, only: %i[show capture mock_paypal contact]
  before_action :require_participant!, only: %i[show capture mock_paypal contact]

  # Buyer purchases list
  def index
    @orders = Current.user.orders_as_buyer
      .includes(:listing, :seller, :rating)
      .newest
  end

  # Seller sales list (paid orders)
  def sold
    @orders = Current.user.orders_as_seller
      .paid
      .includes(:listing, :buyer, :rating)
      .newest
  end

  def create
    listing = Listing.find(params[:listing_id])
    tos = ActiveModel::Type::Boolean.new.cast(params[:tos_accepted])

    result = Orders::CreateCheckout.call(
      listing: listing,
      buyer: Current.user,
      buyer_notes: params[:buyer_notes],
      tos_accepted: tos
    )

    redirect_to result[:approve_url], allow_other_host: true
  rescue Orders::CreateCheckout::Error => e
    redirect_to listing_path(listing), alert: e.message
  end

  def show
  end

  # Open or create the listing conversation for this order’s buyer/seller pair.
  def contact
    conversation = Conversation.find_or_create_for!(
      listing: @order.listing,
      buyer: @order.buyer
    )
    redirect_to conversation
  rescue ArgumentError, ActiveRecord::RecordInvalid => e
    redirect_to order_path(@order), alert: e.message.presence || "Couldn’t open conversation."
  end

  def capture
    unless @order.buyer_id == Current.user.id || Current.user.admin?
      redirect_to root_path, alert: "Not allowed."
      return
    end

    if @order.paid?
      redirect_to order_path(@order), notice: "Payment already recorded."
      return
    end

    result = Paypal::CaptureOrder.call(@order)
    unless result.status.to_s.upcase == "COMPLETED"
      redirect_to order_path(@order), alert: "PayPal payment not completed (#{result.status})."
      return
    end

    Orders::MarkPaid.call(@order, paypal_capture_id: result.capture_id)
    OrderMailer.order_paid_seller(@order).deliver_later
    redirect_to order_path(@order), notice: "Payment confirmed. Pay the seller on PayPal if you haven’t finished checkout."
  rescue Paypal::Client::Error => e
    redirect_to order_path(@order), alert: "PayPal capture failed: #{e.message}"
  rescue StandardError => e
    redirect_to order_path(@order), alert: e.message
  end

  def mock_paypal
    head :not_found unless AppConfig.paypal_mock?
  end

  private

  def set_order
    @order = Order.find(params[:id])
  end

  def require_participant!
    return if @order.buyer_id == Current.user.id || @order.seller_id == Current.user.id || Current.user.admin?

    redirect_to root_path, alert: "Not allowed."
  end
end
