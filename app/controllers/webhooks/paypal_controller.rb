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
      when "PAYMENT.CAPTURE.REFUNDED", "PAYMENT.CAPTURE.REVERSED"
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
      order = find_order_from_resource(resource)
      unless order
        Rails.logger.warn("[PayPal webhook] no order for capture #{resource["id"]}")
        return
      end

      return if order.paid? || order.refunded?

      # For capture events, ensure status completed
      status = resource["status"].to_s.upcase
      return unless status.blank? || status == "COMPLETED"

      Orders::MarkPaid.call(order, paypal_capture_id: resource["id"])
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
      paypal_order_id = related["order_id"].presence || resource["custom_id"].presence
      capture_id = related["capture_id"].presence || capture_id_from_links(resource)

      order = Order.find_by(paypal_order_id: paypal_order_id) if paypal_order_id
      order ||= Order.find_by(paypal_capture_id: capture_id) if capture_id
      order ||= Order.find_by(paypal_capture_id: resource["id"]) if resource["id"].present?
      order
    end

    def capture_id_from_links(resource)
      href = Array(resource["links"]).find { |link| link["rel"].to_s == "up" }&.dig("href")
      href.to_s[%r{/captures/([^/?]+)}, 1]
    end
  end
end
