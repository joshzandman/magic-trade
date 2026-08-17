# frozen_string_literal: true

module Orders
  class RecordPaid
    class Error < StandardError; end

    def self.call(intent:, paypal_order_id:, paypal_capture_id: nil)
      new(intent: intent, paypal_order_id: paypal_order_id, paypal_capture_id: paypal_capture_id).call
    end

    def initialize(intent:, paypal_order_id:, paypal_capture_id: nil)
      @intent = intent
      @paypal_order_id = paypal_order_id
      @paypal_capture_id = paypal_capture_id
    end

    def call
      raise Error, "Missing PayPal order" if @paypal_order_id.blank?

      existing = Order.find_by(paypal_order_id: @paypal_order_id)
      return Orders::MarkPaid.call(existing, paypal_capture_id: @paypal_capture_id) if existing

      order = insert_open_order
      Orders::MarkPaid.call(order, paypal_capture_id: @paypal_capture_id)
    rescue ActiveRecord::RecordNotUnique
      existing = Order.find_by!(paypal_order_id: @paypal_order_id)
      Orders::MarkPaid.call(existing, paypal_capture_id: @paypal_capture_id)
    end

    private

    def insert_open_order
      order = nil
      Listing.transaction do
        listing = Listing.lock.find(@intent.listing_id)
        order = Order.new(
          listing: listing,
          buyer: @intent.buyer,
          seller: listing.user,
          offer: @intent.offer,
          amount_cents: @intent.amount_cents,
          shipping_cents: @intent.shipping_cents,
          ship_to_country: "US",
          currency: @intent.currency,
          status: "open",
          buyer_notes: @intent.buyer_notes,
          tos_accepted_at: Time.current,
          paypal_order_id: @paypal_order_id
        )
        order.assign_shipping_address(@intent.shipping_address)
        order.save!
      end
      order
    end
  end
end
