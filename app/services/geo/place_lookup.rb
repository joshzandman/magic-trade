# frozen_string_literal: true

require "json"
require "net/http"

module Geo
  class PlaceLookup
    CITY_HEADERS = %w[CF-IPCity Cf-Ipcity cf-ipcity X-Appengine-City].freeze
    REGION_CODE_HEADERS = %w[CF-Region-Code Cf-Region-Code cf-region-code].freeze
    REGION_HEADERS = %w[CF-Region Cf-Region cf-region X-Appengine-Region].freeze
    CACHE_TTL = 24.hours
    LOOKUP_TIMEOUT = 2.5

    US_STATE_ABBREV = {
      "ALABAMA" => "AL", "ALASKA" => "AK", "ARIZONA" => "AZ", "ARKANSAS" => "AR",
      "CALIFORNIA" => "CA", "COLORADO" => "CO", "CONNECTICUT" => "CT",
      "DELAWARE" => "DE", "DISTRICT OF COLUMBIA" => "DC", "FLORIDA" => "FL",
      "GEORGIA" => "GA", "HAWAII" => "HI", "IDAHO" => "ID", "ILLINOIS" => "IL",
      "INDIANA" => "IN", "IOWA" => "IA", "KANSAS" => "KS", "KENTUCKY" => "KY",
      "LOUISIANA" => "LA", "MAINE" => "ME", "MARYLAND" => "MD",
      "MASSACHUSETTS" => "MA", "MICHIGAN" => "MI", "MINNESOTA" => "MN",
      "MISSISSIPPI" => "MS", "MISSOURI" => "MO", "MONTANA" => "MT",
      "NEBRASKA" => "NE", "NEVADA" => "NV", "NEW HAMPSHIRE" => "NH",
      "NEW JERSEY" => "NJ", "NEW MEXICO" => "NM", "NEW YORK" => "NY",
      "NORTH CAROLINA" => "NC", "NORTH DAKOTA" => "ND", "OHIO" => "OH",
      "OKLAHOMA" => "OK", "OREGON" => "OR", "PENNSYLVANIA" => "PA",
      "RHODE ISLAND" => "RI", "SOUTH CAROLINA" => "SC", "SOUTH DAKOTA" => "SD",
      "TENNESSEE" => "TN", "TEXAS" => "TX", "UTAH" => "UT", "VERMONT" => "VT",
      "VIRGINIA" => "VA", "WASHINGTON" => "WA", "WEST VIRGINIA" => "WV",
      "WISCONSIN" => "WI", "WYOMING" => "WY"
    }.freeze

    class << self
      attr_accessor :http_adapter
    end

    def self.for(request)
      new(request).place
    end

    def self.state_abbrev(value)
      raw = value.to_s.strip
      return if raw.blank?
      return raw.upcase if raw.match?(/\A[A-Za-z]{2}\z/)

      US_STATE_ABBREV[raw.upcase]
    end

    def initialize(request)
      @request = request
    end

    def place
      headers = from_headers
      if headers[:city].blank? && headers[:region].blank? && headers[:region_code].blank?
        ip_place = from_ip
        headers = headers.merge(ip_place) if ip_place.present?
      end
      headers
    end

    private

    def from_headers
      {
        country_code: CountryLookup.code_for(@request),
        city: first_header(CITY_HEADERS),
        region: first_header(REGION_HEADERS),
        region_code: first_header(REGION_CODE_HEADERS)
      }.compact_blank
    end

    def first_header(names)
      names.each do |name|
        value = @request.headers[name].presence ||
          @request.get_header("HTTP_#{name.to_s.upcase.tr("-", "_")}")
        cleaned = value.to_s.strip
        return cleaned if cleaned.present?
      end
      nil
    end

    def from_ip
      ip = CountryLookup.client_ip_for(@request)
      return if ip.blank?

      key = [ "geo", "place", ip ]
      cached = Rails.cache.read(key)
      return cached if cached.is_a?(Hash) && (cached[:city].present? || cached[:region].present? || cached[:region_code].present?)

      place = self.class.fetch_remote_place(ip)
      if place.present? && (place[:city].present? || place[:region].present? || place[:region_code].present?)
        Rails.cache.write(key, place, expires_in: CACHE_TTL)
      end
      place
    end

    def self.fetch_remote_place(ip)
      fetch_ipwho(ip) || fetch_ipapi(ip)
    end

    def self.fetch_ipwho(ip)
      data = http_json("https://ipwho.is/#{ip}")
      return if data.blank? || data["success"] == false

      normalize_place(
        country_code: data["country_code"],
        city: data["city"],
        region: data["region"],
        region_code: data["region_code"]
      )
    end

    def self.fetch_ipapi(ip)
      data = http_json("https://ipapi.co/#{ip}/json/")
      return if data.blank? || data["error"]

      normalize_place(
        country_code: data["country_code"] || data["country"],
        city: data["city"],
        region: data["region"],
        region_code: data["region_code"]
      )
    end

    def self.normalize_place(country_code:, city:, region:, region_code:)
      {
        country_code: CountryLookup.normalize_code(country_code),
        city: city.to_s.strip.presence,
        region: region.to_s.strip.presence,
        region_code: region_code.to_s.strip.presence
      }.compact.presence
    end

    def self.http_json(url)
      return http_adapter.call(url) if http_adapter

      uri = URI(url)
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = uri.scheme == "https"
      http.open_timeout = LOOKUP_TIMEOUT
      http.read_timeout = LOOKUP_TIMEOUT

      req = Net::HTTP::Get.new(uri.request_uri)
      req["User-Agent"] = "MagicShire/1.0"
      res = http.request(req)
      return unless res.is_a?(Net::HTTPSuccess)

      JSON.parse(res.body)
    rescue StandardError
      nil
    end
  end
end
