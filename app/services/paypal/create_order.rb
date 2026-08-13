module Paypal
  class CreateOrder
    Result = Struct.new(:paypal_order_id, :approve_url, keyword_init: true)

    def self.call(order)
      new(order).call
    end

    def initialize(order)
      @order = order
    end

    def call
      if AppConfig.paypal_mock?
        mock_create
      else
        live_create
      end
    end

    private

    attr_reader :order

    def mock_create
      paypal_id = "MOCK-#{order.id}-#{SecureRandom.hex(4)}"
      # Relative path so Turbo stays same-origin (localhost vs 127.0.0.1).
      Result.new(
        paypal_order_id: paypal_id,
        approve_url: url_helpers.mock_paypal_order_path(order)
      )
    end

    def live_create
      seller_email = order.seller.paypal_email
      raise Paypal::Client::Error, "Seller is missing PayPal email" if seller_email.blank?

      token = order.paypal_return_token
      return_url = url_helpers.capture_order_url(order, paypal_return: token, **url_options)
      cancel_url = url_helpers.order_url(order, paypal_return: token, **url_options)

      payload = {
        intent: "CAPTURE",
        purchase_units: [
          {
            reference_id: order.id.to_s,
            invoice_id: order.id.to_s,
            custom_id: order.id.to_s,
            description: order.listing.title.to_s.truncate(120),
            amount: paypal_amount,
            payee: {
              email_address: seller_email
            }
          }
        ],
        application_context: {
          brand_name: "MagicShire",
          landing_page: "BILLING",
          shipping_preference: "NO_SHIPPING",
          user_action: "PAY_NOW",
          return_url: return_url,
          cancel_url: cancel_url
        }
      }

      data = Paypal::Client.new.post("/v2/checkout/orders", body: payload)
      approve = Array(data["links"]).find { |l| l["rel"] == "approve" }

      Result.new(
        paypal_order_id: data.fetch("id"),
        approve_url: approve&.fetch("href")
      )
    end

    def paypal_amount
      amount = {
        currency_code: order.currency,
        value: format("%.2f", order.amount_dollars)
      }
      return amount unless order.charged_shipping?

      amount[:breakdown] = {
        item_total: { currency_code: order.currency, value: format("%.2f", order.item_dollars) },
        shipping: { currency_code: order.currency, value: format("%.2f", order.shipping_dollars) }
      }
      amount
    end

    def url_helpers
      Rails.application.routes.url_helpers
    end

    def url_options
      uri = URI.parse(AppConfig.app_host)
      opts = { host: uri.host, protocol: uri.scheme }
      opts[:port] = uri.port if uri.port && ![ 80, 443 ].include?(uri.port)
      opts
    end
  end
end
