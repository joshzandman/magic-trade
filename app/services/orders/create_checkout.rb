module Orders
  class CreateCheckout
    class Error < StandardError; end

    def self.call(listing:, buyer:, buyer_notes: nil, tos_accepted: false, offer: nil, country_code: nil, ship_to: nil, address: nil, save_address: true)
      new(
        listing: listing,
        buyer: buyer,
        buyer_notes: buyer_notes,
        tos_accepted: tos_accepted,
        offer: offer,
        country_code: country_code,
        address: address,
        save_address: save_address
      ).call
    end

    def initialize(listing:, buyer:, buyer_notes:, tos_accepted:, offer: nil, country_code: nil, address: nil, save_address: true)
      @listing = listing
      @buyer = buyer
      @buyer_notes = buyer_notes
      @tos_accepted = tos_accepted
      @offer = offer
      @country_code = country_code
      @address = address
      @save_address = save_address
    end

    def call
      raise Error, "You must accept the buyer terms" unless @tos_accepted
      raise Error, "You cannot buy your own listing" if @listing.user_id == @buyer.id
      raise Error, "Seller has not configured PayPal" if @listing.user.paypal_email.blank?
      raise Error, Geo::Restriction.message_for(:purchase) unless Geo::Restriction.allowed?(country_code: @country_code)

      listing = Listing.find(@listing.id)
      raise Error, "Listing is not available" unless listing.status == "active"

      item_cents = if @offer
        raise Error, "That offer is no longer valid" unless @offer.accepted? && @offer.buyer_id == @buyer.id && @offer.listing_id == listing.id
        @offer.amount_cents
      else
        listing.price_cents
      end

      shipping_cents = listing.shipping_cents.to_i
      address = resolved_address
      validate_address!(listing, item_cents, shipping_cents, address)
      persist_buyer_address!

      intent = Paypal::CheckoutIntent.new({
        listing_id: listing.id,
        buyer_id: @buyer.id,
        offer_id: @offer&.id,
        amount_cents: item_cents + shipping_cents,
        shipping_cents: shipping_cents,
        currency: listing.currency,
        buyer_notes: @buyer_notes
      }.merge(address))

      paypal = Paypal::CreateOrder.call(intent)
      intent.paypal_order_id = paypal.paypal_order_id
      intent.store!

      { intent: intent, approve_url: paypal.approve_url }
    rescue Paypal::Client::Error => e
      raise Error, "PayPal error: #{e.message}"
    end

    private

    def resolved_address
      submitted = Order.shipping_address_from(@address || {})
      defaults = @buyer.shipping_address_attributes
      required = ShippingAddress::REQUIRED_FIELDS
      if required.any? { |field| submitted[field].blank? }
        required.each { |field| submitted[field] = defaults[field] if submitted[field].blank? }
      end
      submitted
    end

    def persist_buyer_address!
      return unless @save_address

      @buyer.assign_shipping_address(resolved_address)
      @buyer.save! if @buyer.changed?
    end

    def validate_address!(listing, item_cents, shipping_cents, address)
      probe = Order.new(
        listing: listing,
        buyer: @buyer,
        seller: listing.user,
        offer: @offer,
        amount_cents: item_cents + shipping_cents,
        shipping_cents: shipping_cents,
        ship_to_country: "US",
        currency: listing.currency,
        status: "open",
        buyer_notes: @buyer_notes,
        tos_accepted_at: Time.current
      )
      probe.assign_shipping_address(address)
      return if probe.valid?

      raise Error, probe.errors.full_messages.to_sentence.presence || "Add a US shipping address"
    end
  end
end
