# frozen_string_literal: true

require "ipaddr"
require "json"
require "net/http"

module Geo
  class CountryLookup
    HEADER_NAMES = %w[
      CF-IPCountry
      Cf-Ipcountry
      CloudFront-Viewer-Country
      X-Appengine-Country
      X-Country-Code
      X-Geo-Country
    ].freeze

    CLIENT_IP_HEADERS = %w[
      CF-Connecting-IP
      True-Client-IP
      X-Real-IP
      X-Forwarded-For
    ].freeze

    UNKNOWN_CODES = %w[XX ZZ T1].freeze
    CACHE_TTL = 24.hours
    LOOKUP_TIMEOUT = 1.5

    def self.code_for(request)
      new(request).code
    end

    def initialize(request)
      @request = request
    end

    def code
      override = AppConfig.geo_country_override
      return normalize(override) if override.present?

      header_code || lookup_ip_code
    end

    def self.fetch_remote_country(ip)
      uri = URI("https://api.country.is/#{ip}")
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = true
      http.open_timeout = LOOKUP_TIMEOUT
      http.read_timeout = LOOKUP_TIMEOUT

      res = http.request(Net::HTTP::Get.new(uri.request_uri))
      return unless res.is_a?(Net::HTTPSuccess)

      data = JSON.parse(res.body)
      normalize_code(data["country"])
    rescue StandardError
      nil
    end

    def self.normalize_code(value)
      code = value.to_s.strip.upcase
      return if code.blank? || UNKNOWN_CODES.include?(code)
      return unless code.match?(/\A[A-Z]{2}\z/)

      code
    end

    def self.client_ip_for(request)
      new(request).client_ip
    end

    def client_ip
      CLIENT_IP_HEADERS.each do |name|
        raw = @request.headers[name].presence || env_header(name)
        next if raw.blank?

        raw.to_s.split(",").each do |part|
          ip = part.to_s.strip
          return ip if ip.present? && !private_ip?(ip)
        end
      end

      ip = @request.remote_ip.to_s
      ip if ip.present? && !private_ip?(ip)
    end

    private

    def header_code
      HEADER_NAMES.each do |name|
        [ @request.headers[name], env_header(name) ].each do |value|
          code = normalize(value)
          return code if code.present?
        end
      end
      nil
    end

    def env_header(name)
      @request.get_header("HTTP_#{name.to_s.upcase.tr("-", "_")}")
    end

    def lookup_ip_code
      ip = client_ip
      return if ip.blank? || private_ip?(ip)

      Rails.cache.fetch([ "geo", "country", ip ], expires_in: CACHE_TTL) do
        self.class.fetch_remote_country(ip)
      end
    end

    def private_ip?(ip)
      return true if %w[0.0.0.0 ::].include?(ip)

      addr = IPAddr.new(ip)
      addr.loopback? || addr.private? || addr.link_local?
    rescue IPAddr::InvalidAddressError
      true
    end

    def normalize(value)
      self.class.normalize_code(value)
    end
  end
end
