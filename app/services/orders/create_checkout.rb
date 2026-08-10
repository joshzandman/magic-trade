module Orders
  class CreateCheckout
    class Error < StandardError; end

    def self.call(listing:, buyer:, buyer_notes: nil, tos_accepted: false)
      new(listing: listing, buyer: buyer, buyer_notes: buyer_notes, tos_accepted: tos_accepted).call
    end

    def initialize(listing:, buyer:, buyer_notes:, tos_accepted:)
      @listing = listing
      @buyer = buyer
      @buyer_notes = buyer_notes
      @tos_accepted = tos_accepted
    end

    def call
      raise Error, "You must accept the buyer terms" unless @tos_accepted
      raise Error, "You cannot buy your own listing" if @listing.user_id == @buyer.id
      raise Error, "Seller has not configured PayPal" if @listing.user.paypal_email.blank?

      order = nil

      Listing.transaction do
        listing = Listing.lock.find(@listing.id)
        raise Error, "Listing is not available" unless listing.status == "active"

        order = Order.create!(
          listing: listing,
          buyer: @buyer,
          seller: listing.user,
          amount_cents: listing.price_cents,
          currency: listing.currency,
          status: "pending_payment",
          buyer_notes: @buyer_notes,
          tos_accepted_at: Time.current
        )

        listing.update!(status: "reserved")
      end

      paypal = Paypal::CreateOrder.call(order)
      order.update!(paypal_order_id: paypal.paypal_order_id)

      { order: order, approve_url: paypal.approve_url }
    rescue Paypal::Client::Error => e
      order&.update!(status: "cancelled")
      order&.listing&.update!(status: "active") if order&.listing&.status == "reserved"
      raise Error, "PayPal error: #{e.message}"
    end
  end
end
