# frozen_string_literal: true

require "json"
require "net/http"

module Unsplash
  class RandomSunset
    API_URL = "https://api.unsplash.com/search/photos"
    QUERY = "dark abstract background"
    UTM = { utm_source: "magicshire", utm_medium: "referral" }.freeze
    ALLOWED_HOST = "images.unsplash.com"
    API_BUDGET_PER_HOUR = 20
    API_BLOCK_TTL = 15.minutes
    SEARCH_PER_PAGE = 30
    POOL_PAGES = 3
    POOL_CACHE_TTL = 6.hours

    # Curated dark abstracts used when the API key is missing or the request
    # fails. Image URLs are Unsplash CDN hotlinks.
    FALLBACKS = [
      {
        "id" => "1550684376-efcbd6e3f031",
        "image_url" => "https://images.unsplash.com/photo-1550684376-efcbd6e3f031",
        "photographer_name" => "Pawel Czerwinski",
        "photographer_username" => "pawel_czerwinski"
      },
      {
        "id" => "1478760329108-5c3ed9d495a0",
        "image_url" => "https://images.unsplash.com/photo-1478760329108-5c3ed9d495a0",
        "photographer_name" => "Jeremy Bishop",
        "photographer_username" => "jeremybishop"
      },
      {
        "id" => "1533134486753-c833f0ed4866",
        "image_url" => "https://images.unsplash.com/photo-1533134486753-c833f0ed4866",
        "photographer_name" => "Unsplash",
        "photographer_username" => ""
      }
    ].freeze

    def self.assign!(user, force: false)
      new.assign!(user, force: force)
    end

    def self.pick!(user)
      new.pick!(user)
    end

    def self.record_download!(location)
      new.send(:track_download, location)
    end

    def assign!(user, force: false)
      return user.unsplash_banner if user.unsplash_banner.present? && !force

      photo = pick!(user)
      user.update!(unsplash_banner: photo)
      track_download(photo["download_location"])
      photo
    end

    def pick!(user)
      current_id = user.unsplash_banner.is_a?(Hash) ? user.unsplash_banner["id"] : nil
      fetch(exclude_id: current_id) || fallback(exclude_id: current_id)
    end

    def fetch(exclude_id: nil)
      return if AppConfig.unsplash_access_key.blank?

      pool = photo_pool
      return if pool.blank?

      choose(pool, exclude_id: exclude_id)
    end

    def fallback(exclude_id: nil)
      choose(FALLBACKS, exclude_id: exclude_id)&.dup
    end

    # Already-parsed photo hashes, or raw Unsplash search hits.
    def choose(photos, exclude_id: nil)
      pool = Array(photos).filter_map do |item|
        next item if item.is_a?(Hash) && item["image_url"].present?

        parse(item)
      end
      filtered = exclude_id.present? ? pool.reject { |photo| photo["id"] == exclude_id } : pool
      (filtered.presence || pool).sample
    end

    def photo_pool
      cached = Rails.cache.read(pool_cache_key)
      return cached if cached.present?
      return if api_budget_exhausted?

      pool = load_pool
      Rails.cache.write(pool_cache_key, pool, expires_in: POOL_CACHE_TTL) if pool.present?
      pool.presence
    end

    def load_pool
      photos = []
      (1..POOL_PAGES).each do |page|
        break if api_budget_exhausted?

        results = search_page(page)
        break if results.blank?

        photos.concat(Array(results).filter_map { |item| parse(item) })
      end
      photos.uniq { |photo| photo["id"] }
    end

    def search_page(page)
      uri = URI(API_URL)
      uri.query = URI.encode_www_form(
        query: QUERY,
        orientation: "landscape",
        content_filter: "high",
        per_page: SEARCH_PER_PAGE,
        page: page
      )

      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = true
      http.open_timeout = 3
      http.read_timeout = 4

      req = Net::HTTP::Get.new(uri)
      req["Authorization"] = "Client-ID #{AppConfig.unsplash_access_key}"
      req["Accept-Version"] = "v1"

      res = http.request(req)
      if res.is_a?(Net::HTTPSuccess)
        increment_api_budget!
        return JSON.parse(res.body)["results"]
      end

      mark_api_blocked! if res.code.to_i == 403
      nil
    rescue StandardError
      nil
    end

    def parse(data)
      image_url = data.dig("urls", "raw").presence || data.dig("urls", "regular")
      return unless allowed_image_url?(image_url)

      username = data.dig("user", "username").to_s
      {
        "id" => data["id"],
        "image_url" => image_url,
        "photographer_name" => data.dig("user", "name").presence || username,
        "photographer_username" => username,
        "download_location" => data.dig("links", "download_location")
      }
    end

    def self.resized_url(image_url, width:, height:)
      return unless allowed_image_url?(image_url)

      uri = URI.parse(image_url)
      params = URI.decode_www_form(uri.query.to_s).to_h
      params["w"] = width.to_s
      params["h"] = height.to_s
      params["fit"] = "crop"
      params["crop"] = "entropy"
      params["q"] = "80"
      params["auto"] = "format"
      uri.query = URI.encode_www_form(params)
      uri.to_s
    end

    def self.allowed_image_url?(url)
      uri = URI.parse(url.to_s)
      uri.scheme == "https" && uri.host == ALLOWED_HOST
    rescue URI::InvalidURIError
      false
    end

    def self.photographer_url(username)
      handle = username.to_s
      return unless handle.match?(/\A[A-Za-z0-9_-]+\z/)

      "https://unsplash.com/@#{handle}?#{UTM.to_query}"
    end

    def self.unsplash_home_url
      "https://unsplash.com/?#{UTM.to_query}"
    end

    private

    def allowed_image_url?(url)
      self.class.allowed_image_url?(url)
    end

    def api_budget_exhausted?
      Rails.cache.read(api_block_key).present? || api_calls_this_hour >= API_BUDGET_PER_HOUR
    end

    def api_calls_this_hour
      Rails.cache.read(api_budget_key).to_i
    end

    def increment_api_budget!
      Rails.cache.write(api_budget_key, api_calls_this_hour + 1, expires_in: 70.minutes)
    end

    def mark_api_blocked!
      Rails.cache.write(api_block_key, true, expires_in: API_BLOCK_TTL)
    end

    def api_budget_key
      "unsplash_api_calls:#{Time.current.utc.strftime("%Y%m%d%H")}"
    end

    def api_block_key
      "unsplash_api_blocked"
    end

    def pool_cache_key
      "unsplash_photo_pool:#{QUERY}"
    end

    def track_download(location)
      return if location.blank? || AppConfig.unsplash_access_key.blank?
      return if api_budget_exhausted?
      return unless location.to_s.start_with?("https://api.unsplash.com/")

      uri = URI(location)
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = true
      http.open_timeout = 2
      http.read_timeout = 2
      req = Net::HTTP::Get.new(uri)
      req["Authorization"] = "Client-ID #{AppConfig.unsplash_access_key}"
      req["Accept-Version"] = "v1"
      http.request(req)
      increment_api_budget!
    rescue StandardError
      nil
    end
  end
end
