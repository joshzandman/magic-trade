require "net/http"
require "json"

module Shopify
  class CreateGiftCard
    class Error < StandardError
      attr_reader :status, :body

      def initialize(message, status: nil, body: nil)
        super(message)
        @status = status
        @body = body
      end
    end

    Result = Struct.new(:gift_card_id, :last_characters, :raw, keyword_init: true)

    def self.call(credit_issuance)
      new(credit_issuance).call
    end

    def initialize(credit_issuance)
      @credit = credit_issuance
    end

    def call
      if MagicTrade::Config.shopify_mock?
        mock_create
      else
        live_create
      end
    end

    private

    attr_reader :credit

    def mock_create
      id = "mock_gc_#{credit.id}_#{SecureRandom.hex(3)}"
      Result.new(
        gift_card_id: id,
        last_characters: SecureRandom.hex(2),
        raw: { "gift_card" => { "id" => id, "mock" => true } }
      )
    end

    def live_create
      domain = MagicTrade::Config.shopify_shop_domain
      token = MagicTrade::Config.shopify_admin_access_token
      raise Error, "SHOPIFY_SHOP_DOMAIN and SHOPIFY_ADMIN_ACCESS_TOKEN are required" if domain.blank? || token.blank?

      note = "Magic Trade order ##{credit.order_id} — credit for #{credit.user.shopify_credit_email}"
      body = {
        gift_card: {
          initial_value: format("%.2f", credit.amount_dollars),
          note: note
        }
      }
      version = MagicTrade::Config.shopify_api_version
      uri = URI("https://#{domain}/admin/api/#{version}/gift_cards.json")
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = true

      req = Net::HTTP::Post.new(uri)
      req["Content-Type"] = "application/json"
      req["X-Shopify-Access-Token"] = token
      req.body = JSON.generate(body)

      res = http.request(req)
      data = JSON.parse(res.body.presence || "{}")
      unless res.is_a?(Net::HTTPSuccess)
        message = data.dig("errors") || data["error"] || "Shopify gift card create failed"
        raise Error.new(message.to_s, status: res.code, body: data)
      end

      gc = data.fetch("gift_card")
      Result.new(
        gift_card_id: gc["id"].to_s,
        last_characters: gc["last_characters"],
        raw: data
      )
    end
  end
end
