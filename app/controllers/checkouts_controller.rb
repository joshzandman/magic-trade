# frozen_string_literal: true

class CheckoutsController < ApplicationController
  allow_unauthenticated_access only: :cancel
  prepend_before_action :restore_session_from_paypal_return

  def complete
    intent = load_intent
    unless intent
      redirect_to root_path, alert: "That checkout expired. Start again from the listing."
      return
    end

    unless Current.user.id == intent.buyer_id || Current.user.admin?
      redirect_to root_path, alert: "Not allowed."
      return
    end

    paypal_order_id = params[:token].presence || intent.paypal_order_id
    result = Paypal::CaptureOrder.call(paypal_order_id: paypal_order_id)
    unless result.status.to_s.upcase == "COMPLETED"
      redirect_to listing_path(intent.listing), alert: "PayPal payment not completed (#{result.status})."
      return
    end

    order = Orders::RecordPaid.call(
      intent: intent,
      paypal_order_id: paypal_order_id,
      paypal_capture_id: result.capture_id
    )
    OrderMailer.order_paid_seller(order).deliver_later
    redirect_to order_path(order), notice: "Payment confirmed."
  rescue Paypal::Client::Error => e
    redirect_to listing_path(intent.listing), alert: "PayPal capture failed: #{e.message}"
  rescue StandardError => e
    redirect_to listing_path(intent.listing), alert: e.message
  end

  def cancel
    intent = Paypal::CheckoutIntent.load(params[:paypal_return])
    listing = intent&.listing
    if listing
      redirect_to listing_path(listing), alert: "Payment was cancelled. No order was created."
    else
      redirect_to root_path, alert: "Payment was cancelled. No order was created."
    end
  end

  def mock
    head :not_found and return unless AppConfig.paypal_mock?

    @intent = load_intent
    unless @intent
      redirect_to root_path, alert: "That checkout expired. Start again from the listing."
    end
  end

  private

  def load_intent
    Paypal::CheckoutIntent.load(params[:paypal_return])
  end

  def restore_session_from_paypal_return
    return if find_session_by_cookie

    intent = Paypal::CheckoutIntent.load(params[:paypal_return])
    start_new_session_for(intent.buyer) if intent
  end
end
