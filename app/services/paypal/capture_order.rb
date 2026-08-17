module Paypal
  class CaptureOrder
    Result = Struct.new(:capture_id, :status, :raw, keyword_init: true)

    def self.call(order = nil, paypal_order_id: nil)
      new(order: order, paypal_order_id: paypal_order_id).call
    end

    def initialize(order: nil, paypal_order_id: nil)
      @order = order
      @paypal_order_id = paypal_order_id.presence || order&.paypal_order_id
    end

    def call
      if AppConfig.paypal_mock?
        mock_capture
      else
        live_capture
      end
    end

    private

    attr_reader :order, :paypal_order_id

    def mock_capture
      suffix = order&.id || paypal_order_id || SecureRandom.hex(4)
      Result.new(
        capture_id: "MOCK-CAPTURE-#{suffix}-#{SecureRandom.hex(4)}",
        status: "COMPLETED",
        raw: { "mock" => true }
      )
    end

    def live_capture
      raise Paypal::Client::Error, "Missing paypal_order_id" if paypal_order_id.blank?

      data = Paypal::Client.new.post("/v2/checkout/orders/#{paypal_order_id}/capture")
      capture = data.dig("purchase_units", 0, "payments", "captures", 0) || {}

      Result.new(
        capture_id: capture["id"],
        status: capture["status"] || data["status"],
        raw: data
      )
    end
  end
end
