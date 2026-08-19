# frozen_string_literal: true

module Orders
  class RequestReviews
    def self.call(seller)
      new(seller).call
    end

    def initialize(seller)
      @seller = seller
    end

    def call
      sent = 0

      review_requestable_orders.find_each do |order|
        next unless request_review!(order)

        notify_buyer(order)
        sent += 1
      end

      sent
    end

    private

    def review_requestable_orders
      ids = @seller.orders_as_seller.merge(Order.review_requestable).pluck(:id)
      Order.where(id: ids).includes(:buyer, :listing, :rating)
    end

    def request_review!(order)
      order.with_lock do
        return false unless order.review_requestable?

        order.update!(review_requested_at: Time.current)
        true
      end
    end

    def notify_buyer(order)
      title = "Please leave a review for “#{order.listing.title}”"
      Notification.notify!(
        user: order.buyer,
        actor: @seller,
        kind: "review_request",
        title: title,
        body: "#{@seller.display_name} asked if you’d leave a star rating when you have a minute.",
        url: Rails.application.routes.url_helpers.order_path(order),
        notifiable: order
      )
      OrderMailer.review_request(order).deliver_later
    end
  end
end
