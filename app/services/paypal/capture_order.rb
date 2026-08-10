module Paypal
  class CaptureOrder
    Result = Struct.new(:capture_id, :status, :raw, keyword_init: true)

    def self.call(order)
      new(order).call
    end

    def initialize(order)
      @order = order
    end

    def call
      if MagicTrade::Config.paypal_mock?
        mock_capture
      else
        live_capture
      end
    end

    private

    attr_reader :order

    def mock_capture
      Result.new(
        capture_id: "MOCK-CAPTURE-#{order.id}-#{SecureRandom.hex(4)}",
        status: "COMPLETED",
        raw: { "mock" => true }
      )
    end

    def live_capture
      raise Paypal::Client::Error, "Missing paypal_order_id" if order.paypal_order_id.blank?

      data = Paypal::Client.new.post("/v2/checkout/orders/#{order.paypal_order_id}/capture")
      capture = data.dig("purchase_units", 0, "payments", "captures", 0) || {}

      Result.new(
        capture_id: capture["id"],
        status: capture["status"] || data["status"],
        raw: data
      )
    end
  end
end
