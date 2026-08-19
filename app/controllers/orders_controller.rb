class OrdersController < ApplicationController
  prepend_before_action :restore_session_from_paypal_return, only: %i[show capture]
  before_action :set_order, only: %i[show capture mock_paypal contact ship refund relist request_review]
  before_action :require_participant!, only: %i[show capture mock_paypal contact ship refund relist request_review]
  rate_limit to: 10, within: 1.hour, only: :request_review, with: -> { redirect_to sold_path, alert: "Try again later." }

  PURCHASE_FILTERS = %w[all paid refunded].freeze
  SOLD_FILTERS = %w[all paid to_ship shipped refunded].freeze

  # Buyer purchases list — paid only; abandoned PayPal checkouts stay off this page.
  def index
    @filter = PURCHASE_FILTERS.include?(params[:filter].to_s) ? params[:filter].to_s : "all"
    @q = params[:q].to_s.strip
    base = Current.user.orders_as_buyer.recorded
    @counts = {
      all: base.count,
      paid: base.paid.count,
      refunded: base.refunded.count
    }
    @orders = filter_and_search_orders(base.includes(:seller, :rating, listing: { photos_attachments: :blob }))
  end

  # Seller sales list (paid + refunded)
  def sold
    @filter = SOLD_FILTERS.include?(params[:filter].to_s) ? params[:filter].to_s : "all"
    @q = params[:q].to_s.strip
    base = Current.user.orders_as_seller.recorded
    @counts = {
      all: base.count,
      paid: base.paid.count,
      to_ship: base.paid.where(shipped_at: nil).count,
      shipped: base.paid.where.not(shipped_at: nil).count,
      refunded: base.refunded.count
    }
    @orders = filter_and_search_orders(base.includes(:buyer, :rating, listing: { photos_attachments: :blob }))
  end

  def request_review
    unless @order.seller_id == Current.user.id || Current.user.admin?
      redirect_to order_path(@order), alert: "Only the seller can request a review."
      return
    end

    if Orders::RequestReview.call(@order, by: Current.user)
      redirect_back_to sold_path, notice: "A request has been sent!"
    else
      redirect_back_to sold_path, alert: "That sale isn’t eligible for a review request."
    end
  end

  def create
    listing = Listing.from_param!(params[:listing_id])
    unless marketplace_region_allowed?
      redirect_to listing_path(listing), alert: Geo::Restriction.message_for(:purchase)
      return
    end

    tos = ActiveModel::Type::Boolean.new.cast(params[:tos_accepted])

    result = Orders::CreateCheckout.call(
      listing: listing,
      buyer: Current.user,
      buyer_notes: params[:buyer_notes],
      tos_accepted: tos,
      country_code: request_country_code,
      address: params,
      save_address: ActiveModel::Type::Boolean.new.cast(params[:save_address])
    )

    redirect_to result[:approve_url], allow_other_host: true
  rescue Orders::CreateCheckout::Error => e
    redirect_to listing_path(listing), alert: e.message
  end

  def show
    return unless @order.open?

    listing = @order.listing
    @order.destroy! if @order.buyer_id == Current.user.id
    redirect_to listing_path(listing), alert: "Payment was cancelled. No order was created."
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

  def ship
    unless @order.seller_id == Current.user.id || Current.user.admin?
      redirect_to order_path(@order), alert: "Only the seller can mark this shipped."
      return
    end

    Orders::MarkShipped.call(@order, tracking_number: params[:tracking_number])
    notice = @order.tracking_number.present? ? "Marked as shipped." : "Marked as shipped. Add tracking anytime."
    redirect_to order_path(@order), notice: notice
  rescue Orders::MarkShipped::Error => e
    redirect_to order_path(@order), alert: e.message
  end

  def refund
    unless @order.seller_id == Current.user.id || Current.user.admin?
      redirect_to order_path(@order), alert: "Only the seller can mark this refunded."
      return
    end

    Orders::MarkRefunded.call(@order)
    if @order.refunded?
      redirect_to order_path(@order), notice: "Order marked as refunded."
    else
      redirect_to order_path(@order), alert: "Only a paid order can be marked refunded."
    end
  end

  def relist
    unless @order.seller_id == Current.user.id || Current.user.admin?
      redirect_to order_path(@order), alert: "Only the seller can relist this item."
      return
    end
    unless @order.refunded?
      redirect_to order_path(@order), alert: "Relist is only available after a refund."
      return
    end

    listing = @order.listing
    listing.relist!
    redirect_to listing_path(listing), notice: "Listing is live again."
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

  # PayPal "return to merchant" is a cross-site GET. Safari/Chrome often drop
  # the Lax session cookie on that hop. The signed token lets us sign the buyer
  # back in without sending them through a fresh login.
  def restore_session_from_paypal_return
    return if find_session_by_cookie

    order = Order.find_by_paypal_return_token(params[:paypal_return])
    return unless order && order.id == params[:id].to_i

    start_new_session_for(order.buyer)
  end

  def filter_and_search_orders(scope)
    scope = case @filter
    when "paid" then scope.paid
    when "refunded" then scope.refunded
    when "to_ship" then scope.paid.where(shipped_at: nil)
    when "shipped" then scope.paid.where.not(shipped_at: nil)
    else scope
    end

    if @q.present?
      like = "%#{Order.sanitize_sql_like(@q.downcase)}%"
      scope = scope.joins(:listing).where("LOWER(listings.title) LIKE ?", like)
    end

    scope.newest
  end

  def require_participant!
    return if @order.buyer_id == Current.user.id || @order.seller_id == Current.user.id || Current.user.admin?

    redirect_to root_path, alert: "Not allowed."
  end
end
