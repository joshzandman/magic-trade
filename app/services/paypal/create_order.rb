module Paypal
  class CreateOrder
    Result = Struct.new(:paypal_order_id, :approve_url, keyword_init: true)

    def self.call(intent)
      new(intent).call
    end

    def initialize(intent)
      @intent = intent
    end

    def call
      if AppConfig.paypal_mock?
        mock_create
      else
        live_create
      end
    end

    private

    attr_reader :intent

    def mock_create
      paypal_id = "MOCK-#{intent.listing_id}-#{SecureRandom.hex(4)}"
      # Relative path so Turbo stays same-origin (localhost vs 127.0.0.1).
      Result.new(
        paypal_order_id: paypal_id,
        approve_url: url_helpers.mock_checkout_path(paypal_return: intent.token)
      )
    end

    def live_create
      seller_email = intent.seller.paypal_email
      raise Paypal::Client::Error, "Seller is missing PayPal email" if seller_email.blank?

      token = intent.token
      return_url = url_helpers.complete_checkout_url(paypal_return: token, **url_options)
      cancel_url = url_helpers.cancel_checkout_url(paypal_return: token, **url_options)

      payload = {
        intent: "CAPTURE",
        purchase_units: [
          {
            reference_id: "listing-#{intent.listing_id}",
            invoice_id: "ms-#{intent.listing_id}-#{intent.buyer_id}-#{SecureRandom.hex(4)}",
            custom_id: [ intent.listing_id, intent.buyer_id, intent.offer_id.to_i ].join(":"),
            description: intent.listing.title.to_s.truncate(120),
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
        currency_code: intent.currency,
        value: format("%.2f", intent.amount_dollars)
      }
      return amount unless intent.charged_shipping?

      amount[:breakdown] = {
        item_total: { currency_code: intent.currency, value: format("%.2f", intent.item_dollars) },
        shipping: { currency_code: intent.currency, value: format("%.2f", intent.shipping_dollars) }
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
