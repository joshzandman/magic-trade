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
      when "PAYMENT.CAPTURE.DENIED", "PAYMENT.CAPTURE.REFUNDED"
        Rails.logger.warn("[PayPal webhook] #{event_type}: #{event.dig("resource", "id")}")
      end

      head :ok
    rescue JSON::ParserError
      head :bad_request
    end

    private

    def handle_capture_completed(event)
      resource = event["resource"] || {}
      capture_id = resource["id"]
      # Capture resource may include supplementary_data.related_ids.order_id
      paypal_order_id = resource.dig("supplementary_data", "related_ids", "order_id")
      paypal_order_id ||= resource["custom_id"]

      order = if paypal_order_id.present?
        Order.find_by(paypal_order_id: paypal_order_id)
      end

      # Fallback: match by capture already stored or reference in invoice_id
      order ||= Order.find_by(paypal_capture_id: capture_id) if capture_id.present?

      unless order
        Rails.logger.warn("[PayPal webhook] no order for capture #{capture_id} order #{paypal_order_id}")
        return
      end

      return if order.paid?

      # For capture events, ensure status completed
      status = resource["status"].to_s.upcase
      return unless status.blank? || status == "COMPLETED"

      Orders::MarkPaid.call(order, paypal_capture_id: capture_id)
      OrderMailer.order_paid_seller(order).deliver_later
    end
  end
end
