module Orders
  class CreateCheckout
    class Error < StandardError; end

    def self.call(listing:, buyer:, buyer_notes: nil, tos_accepted: false, offer: nil, country_code: nil, ship_to: nil)
      new(
        listing: listing,
        buyer: buyer,
        buyer_notes: buyer_notes,
        tos_accepted: tos_accepted,
        offer: offer,
        country_code: country_code,
        ship_to: ship_to
      ).call
    end

    def initialize(listing:, buyer:, buyer_notes:, tos_accepted:, offer: nil, country_code: nil, ship_to: nil)
      @listing = listing
      @buyer = buyer
      @buyer_notes = buyer_notes
      @tos_accepted = tos_accepted
      @offer = offer
      @country_code = country_code
      @ship_to = resolve_ship_to(buyer, ship_to, country_code)
    end

    def call
      raise Error, "You must accept the buyer terms" unless @tos_accepted
      raise Error, "You cannot buy your own listing" if @listing.user_id == @buyer.id
      raise Error, "Seller has not configured PayPal" if @listing.user.paypal_email.blank?
      raise Error, Geo::Restriction.message_for(:purchase) unless Geo::Restriction.allowed?(country_code: @country_code)

      order = nil

      Listing.transaction do
        listing = Listing.lock.find(@listing.id)
        raise Error, "Listing is not available" unless listing.status == "active"

        item_cents = if @offer
          raise Error, "That offer is no longer valid" unless @offer.accepted? && @offer.buyer_id == @buyer.id && @offer.listing_id == listing.id
          @offer.amount_cents
        else
          listing.price_cents
        end

        shipping_cents = listing.shipping_cents_for(@ship_to)

        order = Order.create!(
          listing: listing,
          buyer: @buyer,
          seller: listing.user,
          offer: @offer,
          amount_cents: item_cents + shipping_cents,
          shipping_cents: shipping_cents,
          ship_to_country: @ship_to,
          currency: listing.currency,
          status: "open",
          buyer_notes: @buyer_notes,
          tos_accepted_at: Time.current
        )
      end

      paypal = Paypal::CreateOrder.call(order)
      order.update!(paypal_order_id: paypal.paypal_order_id)

      { order: order, approve_url: paypal.approve_url }
    rescue Paypal::Client::Error => e
      order&.update!(status: "cancelled")
      raise Error, "PayPal error: #{e.message}"
    end

    private

    def resolve_ship_to(buyer, ship_to, country_code)
      if buyer && Geo::Restriction.allowed_country?(buyer.country_code)
        Listing.normalize_ship_to(buyer.country_code)
      else
        Listing.normalize_ship_to(ship_to.presence || country_code)
      end
    end
  end
end
