# frozen_string_literal: true

module Paypal
  # Signed, cache-backed checkout payload. No Order row until PayPal captures.
  class CheckoutIntent
    PURPOSE = "paypal.checkout"
    EXPIRES_IN = 2.hours
    CACHE_PREFIX = "paypal_checkout/"

    ATTRIBUTES = %i[
      id listing_id buyer_id offer_id
      amount_cents shipping_cents currency
      ship_to_name ship_to_line1 ship_to_line2
      ship_to_city ship_to_state ship_to_postal_code ship_to_email
      buyer_notes paypal_order_id
    ].freeze

    attr_accessor :paypal_order_id
    attr_reader(*(ATTRIBUTES - [ :paypal_order_id ]))

    def initialize(attrs = {})
      attrs = attrs.to_h.symbolize_keys
      ATTRIBUTES.each do |name|
        instance_variable_set(:"@#{name}", attrs[name])
      end
      @id = @id.presence || SecureRandom.urlsafe_base64(16)
    end

    def token
      self.class.sign(payload)
    end

    def self.sign(payload)
      verifier.generate(payload, purpose: PURPOSE, expires_in: EXPIRES_IN)
    end

    def self.load(token)
      return if token.blank?

      data = verifier.verified(token.to_s, purpose: PURPOSE)
      return unless data

      intent = new(data)
      cached = Rails.cache.read("#{CACHE_PREFIX}id/#{intent.id}")
      if cached
        cached_id = cached.symbolize_keys[:paypal_order_id]
        intent.paypal_order_id = cached_id if intent.paypal_order_id.blank?
      end
      intent
    rescue ActiveSupport::MessageVerifier::InvalidSignature
      nil
    end

    def store!
      Rails.cache.write("#{CACHE_PREFIX}id/#{id}", payload, expires_in: EXPIRES_IN)
      return if paypal_order_id.blank?

      Rails.cache.write("#{CACHE_PREFIX}pp/#{paypal_order_id}", payload, expires_in: EXPIRES_IN)
    end

    def self.find_by_paypal_order_id(id)
      return if id.blank?

      data = Rails.cache.read("#{CACHE_PREFIX}pp/#{id}")
      new(data) if data
    end

    # Webhook fallback when cache missed: listing:buyer:offer in PayPal custom_id.
    def self.from_custom_id(custom_id, paypal_order_id: nil)
      listing_id, buyer_id, offer_id = custom_id.to_s.split(":")
      listing = Listing.find_by(id: listing_id)
      buyer = User.find_by(id: buyer_id)
      return unless listing && buyer

      offer = Offer.find_by(id: offer_id) if offer_id.to_i.positive?
      item_cents = offer&.amount_cents || listing.price_cents
      shipping_cents = listing.shipping_cents.to_i

      new({
        listing_id: listing.id,
        buyer_id: buyer.id,
        offer_id: offer&.id,
        amount_cents: item_cents + shipping_cents,
        shipping_cents: shipping_cents,
        currency: listing.currency,
        paypal_order_id: paypal_order_id
      }.merge(buyer.shipping_address_attributes))
    end

    def listing
      @listing ||= Listing.find(listing_id)
    end

    def buyer
      @buyer ||= User.find(buyer_id)
    end

    def seller
      listing.user
    end

    def offer
      return if offer_id.blank?

      @offer ||= Offer.find(offer_id)
    end

    def amount_dollars
      amount_cents.to_i / 100.0
    end

    def shipping_dollars
      shipping_cents.to_i / 100.0
    end

    def item_cents
      amount_cents.to_i - shipping_cents.to_i
    end

    def item_dollars
      item_cents / 100.0
    end

    def charged_shipping?
      shipping_cents.to_i.positive?
    end

    def shipping_address
      ShippingAddress::FIELDS.index_with { |field| public_send(field) }
    end

    private

    def payload
      ATTRIBUTES.index_with { |name| public_send(name) }.compact
    end

    def self.verifier
      Rails.application.message_verifier("paypal/checkout_intent")
    end
    private_class_method :verifier
  end
end
