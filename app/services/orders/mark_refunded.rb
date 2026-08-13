# frozen_string_literal: true

module Orders
  class MarkRefunded
    def self.call(order)
      new(order).call
    end

    def initialize(order)
      @order = order
    end

    def call
      Order.transaction do
        @order.lock!
        return @order if @order.refunded?
        return @order unless @order.paid?

        @order.update!(status: "refunded")

        seller = User.lock.find(@order.seller_id)
        if seller.completed_sales_count.positive?
          seller.decrement!(:completed_sales_count)
        end
      end

      notify_participants
      @order.reload
    end

    private

    def notify_participants
      title = "Refunded: #{@order.listing.title}"
      body = "PayPal refund recorded for $#{format("%.2f", @order.amount_dollars)}."
      url = Rails.application.routes.url_helpers.order_path(@order)

      [ @order.buyer, @order.seller ].each do |user|
        Notification.notify!(
          user: user,
          actor: user == @order.buyer ? @order.seller : @order.buyer,
          kind: "system",
          title: title,
          body: body,
          url: url,
          notifiable: @order
        )
      end
    end
  end
end
