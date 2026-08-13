module Orders
  class MarkPaid
    def self.call(order, paypal_capture_id: nil)
      new(order, paypal_capture_id: paypal_capture_id).call
    end

    def initialize(order, paypal_capture_id: nil)
      @order = order
      @paypal_capture_id = paypal_capture_id
    end

    def call
      Order.transaction do
        @order.lock!
        return @order if @order.paid?
        raise "Order is #{@order.status}, cannot mark paid" unless @order.open?

        @order.update!(
          status: "paid",
          paid_at: Time.current,
          paypal_capture_id: @paypal_capture_id.presence || @order.paypal_capture_id
        )

        listing = @order.listing.lock!
        listing.update!(status: "sold") unless listing.status == "sold"

        # Close any other open checkouts for this listing
        Order.open_orders.where(listing_id: listing.id).where.not(id: @order.id).update_all(
          status: "cancelled",
          updated_at: Time.current
        )
        listing.offers.open.find_each(&:cancel_for_sale!)

        @order.seller.increment!(:completed_sales_count)
      end

      Notification.notify!(
        user: @order.seller,
        actor: @order.buyer,
        kind: "order_paid",
        title: "Sold: #{@order.listing.title}",
        body: "$#{format("%.2f", @order.amount_dollars)} paid via PayPal. Arrange shipping with the buyer.",
        url: Rails.application.routes.url_helpers.order_path(@order),
        notifiable: @order
      )

      LiveEvent.record!(
        kind: "sale",
        title: "#{@order.listing.title} sold",
        body: "$#{format("%.2f", @order.amount_dollars)} · #{@order.buyer.display_name} → #{@order.seller.display_name}",
        url: Rails.application.routes.url_helpers.order_path(@order),
        actor: @order.buyer
      )

      @order.reload
    end
  end
end
