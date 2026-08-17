require "net/http"
require "json"
require "base64"

module Paypal
  class Client
    class Error < StandardError
      attr_reader :status, :body

      def initialize(message, status: nil, body: nil)
        super(message)
        @status = status
        @body = body
      end
    end

    def initialize
      @base_url = AppConfig.paypal_base_url
      @client_id = AppConfig.paypal_client_id
      @client_secret = AppConfig.paypal_client_secret
    end

    def post(path, body: nil, headers: {})
      request(:post, path, body: body, headers: headers)
    end

    def get(path, headers: {})
      request(:get, path, headers: headers)
    end

    def access_token
      raise Error, "PAYPAL_CLIENT_ID and PAYPAL_CLIENT_SECRET are required" if @client_id.blank? || @client_secret.blank?

      uri = URI("#{@base_url}/v1/oauth2/token")
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = true

      req = Net::HTTP::Post.new(uri)
      req["Authorization"] = "Basic #{Base64.strict_encode64("#{@client_id}:#{@client_secret}")}"
      req["Content-Type"] = "application/x-www-form-urlencoded"
      req.body = "grant_type=client_credentials"

      res = http.request(req)
      data = parse_json(res.body)
      return data.fetch("access_token") if res.is_a?(Net::HTTPSuccess)

      detail = oauth_error_detail(data)
      Rails.logger.error("[PayPal] OAuth failed mode=#{AppConfig.paypal_mode} host=#{uri.host} status=#{res.code} #{detail}")
      raise Error.new(
        "PayPal OAuth failed (#{AppConfig.paypal_mode} #{uri.host}: #{detail})",
        status: res.code,
        body: data
      )
    end

    private

    def request(method, path, body: nil, headers: {})
      uri = URI("#{@base_url}#{path}")
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = true

      req = method == :get ? Net::HTTP::Get.new(uri) : Net::HTTP::Post.new(uri)
      req["Authorization"] = "Bearer #{access_token}"
      req["Content-Type"] = "application/json"
      req["Accept"] = "application/json"
      headers.each { |k, v| req[k] = v }
      req.body = JSON.generate(body) if body

      res = http.request(req)
      data = parse_json(res.body)
      unless res.is_a?(Net::HTTPSuccess)
        message = data.is_a?(Hash) ? (data["message"] || data["error_description"] || data["name"] || "PayPal API error") : "PayPal API error"
        raise Error.new(message, status: res.code, body: data)
      end
      data
    end

    def oauth_error_detail(data)
      return "empty response" unless data.is_a?(Hash)

      [ data["error"], data["error_description"] ].compact.join(" — ").presence ||
        data["name"] ||
        data["message"] ||
        "unknown error"
    end

    def parse_json(raw)
      return {} if raw.blank?

      JSON.parse(raw)
    rescue JSON::ParserError
      { "raw" => raw }
    end
  end
end
