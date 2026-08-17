module Webhooks
  class PaypalController < ApplicationController
    allow_unauthenticated_access
    skip_before_action :verify_authenticity_token

    def create
      raw = request.raw_post
      headers = request.headers.to_h

      unless Paypal::VerifyWebhook.call(headers: headers, body: raw)
        head :unauthorized
        return
      end

      event = JSON.parse(raw)
      event_type = event["event_type"]

      case event_type
      when "PAYMENT.CAPTURE.COMPLETED", "CHECKOUT.ORDER.APPROVED"
        handle_capture_completed(event)
      when "PAYMENT.CAPTURE.REFUNDED", "PAYMENT.CAPTURE.REVERSED", "PAYMENT.SALE.REFUNDED", "PAYMENT.SALE.REVERSED"
        handle_capture_refunded(event)
      when "PAYMENT.CAPTURE.DENIED"
        Rails.logger.warn("[PayPal webhook] #{event_type}: #{event.dig("resource", "id")}")
      end

      head :ok
    rescue JSON::ParserError
      head :bad_request
    end

    private

    def handle_capture_completed(event)
      resource = event["resource"] || {}
      related = resource.dig("supplementary_data", "related_ids") || {}
      paypal_order_id = related["order_id"].presence
      order = find_order_from_resource(resource)

      status = resource["status"].to_s.upcase
      return unless status.blank? || status == "COMPLETED"

      if order
        return if order.paid? || order.refunded?

        Orders::MarkPaid.call(order, paypal_capture_id: resource["id"])
        OrderMailer.order_paid_seller(order).deliver_later
        return
      end

      intent = Paypal::CheckoutIntent.find_by_paypal_order_id(paypal_order_id)
      intent ||= Paypal::CheckoutIntent.from_custom_id(resource["custom_id"], paypal_order_id: paypal_order_id)
      unless intent
        Rails.logger.warn("[PayPal webhook] no order for capture #{resource["id"]}")
        return
      end

      order = Orders::RecordPaid.call(
        intent: intent,
        paypal_order_id: paypal_order_id,
        paypal_capture_id: resource["id"]
      )
      OrderMailer.order_paid_seller(order).deliver_later
    end

    def handle_capture_refunded(event)
      resource = event["resource"] || {}
      order = find_order_from_resource(resource)
      unless order
        Rails.logger.warn("[PayPal webhook] no order for refund #{resource["id"]}")
        return
      end

      Orders::MarkRefunded.call(order)
    end

    def find_order_from_resource(resource)
      related = resource.dig("supplementary_data", "related_ids") || {}
      paypal_order_id = related["order_id"].presence
      capture_id = related["capture_id"].presence || capture_id_from_links(resource)
      magicshire_id = numeric_id(resource["custom_id"]) || numeric_id(resource["invoice_id"]) || numeric_id(resource["reference_id"])

      order = Order.find_by(id: magicshire_id) if magicshire_id
      order ||= Order.find_by(paypal_order_id: paypal_order_id) if paypal_order_id
      order ||= Order.find_by(paypal_capture_id: capture_id) if capture_id
      order ||= Order.find_by(paypal_capture_id: resource["id"]) if resource["id"].present?
      order ||= Order.find_by(paypal_order_id: resource["custom_id"]) if resource["custom_id"].present?
      order
    end

    def capture_id_from_links(resource)
      hrefs = Array(resource["links"]).filter_map { |link| link["href"] }
      hrefs.each do |href|
        id = href.to_s[%r{/captures/([^/?]+)}, 1]
        return id if id.present?
      end
      nil
    end

    def numeric_id(value)
      value.to_s.strip.then { |id| id.match?(/\A\d+\z/) ? id.to_i : nil }
    end
  end
end
