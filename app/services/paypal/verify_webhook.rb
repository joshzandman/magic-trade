module Paypal
  class VerifyWebhook
    def self.call(headers:, body:)
      new(headers: headers, body: body).call
    end

    def initialize(headers:, body:)
      @headers = headers
      @body = body
    end

    def call
      return true if MagicTrade::Config.paypal_mock?
      return true if Rails.env.development? && MagicTrade::Config.paypal_webhook_id.blank?

      webhook_id = MagicTrade::Config.paypal_webhook_id
      raise Paypal::Client::Error, "PAYPAL_WEBHOOK_ID is required" if webhook_id.blank?

      transmission_id = header("PAYPAL-TRANSMISSION-ID")
      timestamp = header("PAYPAL-TRANSMISSION-TIME")
      cert_url = header("PAYPAL-CERT-URL")
      auth_algo = header("PAYPAL-AUTH-ALGO")
      transmission_sig = header("PAYPAL-TRANSMISSION-SIG")

      payload = {
        auth_algo: auth_algo,
        cert_url: cert_url,
        transmission_id: transmission_id,
        transmission_sig: transmission_sig,
        transmission_time: timestamp,
        webhook_id: webhook_id,
        webhook_event: JSON.parse(@body)
      }

      data = Paypal::Client.new.post("/v1/notifications/verify-webhook-signature", body: payload)
      data["verification_status"] == "SUCCESS"
    end

    private

    def header(name)
      @headers[name] || @headers[name.downcase] || @headers[name.titleize.tr(" ", "-")]
    end
  end
end
