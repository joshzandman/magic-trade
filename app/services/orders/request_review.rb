# frozen_string_literal: true

module Orders
  class RequestReview
    def self.call(order, by:)
      new(order, by: by).call
    end

    def initialize(order, by:)
      @order = order
      @seller = by
    end

    def call
      return false unless allowed_seller?
      return false unless request_review!

      notify_buyer
      true
    end

    private

    def allowed_seller?
      @seller.present? && (@order.seller_id == @seller.id || @seller.admin?)
    end

    def request_review!
      @order.with_lock do
        return false unless @order.review_requestable?

        @order.update!(review_requested_at: Time.current)
        true
      end
    end

    def notify_buyer
      title = "Please leave a review for “#{@order.listing.title}”"
      Notification.notify!(
        user: @order.buyer,
        actor: @seller,
        kind: "review_request",
        title: title,
        body: "#{@seller.display_name} asked if you’d leave a star rating when you have a minute.",
        url: Rails.application.routes.url_helpers.order_path(@order),
        notifiable: @order
      )
      OrderMailer.review_request(@order).deliver_later
    end
  end
end
