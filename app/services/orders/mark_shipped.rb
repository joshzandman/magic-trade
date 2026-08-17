# frozen_string_literal: true

module Orders
  class MarkShipped
    class Error < StandardError; end

    def self.call(order, tracking_number: nil)
      new(order, tracking_number: tracking_number).call
    end

    def initialize(order, tracking_number: nil)
      @order = order
      @tracking_number = tracking_number.to_s.strip.presence
    end

    def call
      first_ship = false

      Order.transaction do
        @order.lock!
        raise Error, "Only paid orders can be marked shipped" unless @order.paid?

        first_ship = !@order.shipped?
        @order.shipped_at ||= Time.current
        @order.tracking_number = @tracking_number if @tracking_number.present?
        @order.save!
      end

      notify_buyer if first_ship
      @order.reload
    end

    private

    def notify_buyer
      body = "The seller marked this as shipped."
      body += " Tracking: #{@order.tracking_number}." if @order.tracking_number.present?

      Notification.notify!(
        user: @order.buyer,
        actor: @order.seller,
        kind: "order_shipped",
        title: "Shipped: #{@order.listing.title}",
        body: body,
        url: Rails.application.routes.url_helpers.order_path(@order),
        notifiable: @order
      )
      OrderMailer.order_shipped_buyer(@order).deliver_later
    end
  end
end
