# frozen_string_literal: true

module Listings
  class DemoVideo
    MAX_URL = 500
    MAX_TITLE = 200
    YOUTUBE_KEEP = %w[v t start end].freeze
    TRACKING_PARAMS = %w[
      si ref referrer referral ref_src ref_url
      fbclid gclid gbraid wbraid dclid msclkid ttclid twclid li_fat_id
      mc_cid mc_eid igshid igsh feature pp sp ab_channel
      affiliate aff aff_id affiliate_id partner partner_id
      source campaign share_source sharesource scid
    ].freeze

    def self.normalize(raw)
      value = raw.to_s.strip
      return if value.blank?

      value = "https://#{value}" unless value.match?(/\Ahttps?:\/\//i)
      strip_referral_params(value).truncate(MAX_URL)
    end

    def self.href(raw)
      uri = parse_http(raw)
      uri&.to_s
    end

    def self.title_for(raw)
      uri = parse_http(raw)
      return if uri.blank?

      fetched = fetch_oembed_title(uri) unless Rails.env.test?
      (fetched.presence || fallback_title(uri)).to_s.squish.truncate(MAX_TITLE)
    end

    def self.parse_http(raw)
      value = normalize(raw)
      return if value.blank?

      uri = URI.parse(value)
      return unless uri.is_a?(URI::HTTP) && uri.host.present? && uri.host.exclude?(" ")

      uri
    rescue URI::InvalidURIError
      nil
    end

    def self.fetch_oembed_title(uri)
      endpoint = oembed_endpoint(uri)
      return if endpoint.blank?

      http = Net::HTTP.new(endpoint.host, endpoint.port)
      http.use_ssl = endpoint.scheme == "https"
      http.open_timeout = 2
      http.read_timeout = 2

      res = http.request(Net::HTTP::Get.new(endpoint))
      return unless res.is_a?(Net::HTTPSuccess)

      JSON.parse(res.body)["title"].to_s.presence
    rescue StandardError
      nil
    end

    def self.oembed_endpoint(uri)
      host = uri.host.to_s.downcase.sub(/\Awww\./, "")
      encoded = URI.encode_www_form_component(uri.to_s)

      if host == "youtu.be" || host.end_with?("youtube.com") || host.end_with?("youtube-nocookie.com")
        URI("https://www.youtube.com/oembed?url=#{encoded}&format=json")
      elsif host.end_with?("vimeo.com")
        URI("https://vimeo.com/api/oembed.json?url=#{encoded}")
      end
    end

    def self.fallback_title(uri)
      host = uri.host.to_s.downcase.sub(/\Awww\./, "")
      case host
      when "youtu.be", /youtube\.com\z/, /youtube-nocookie\.com\z/ then "YouTube video"
      when /vimeo\.com\z/ then "Vimeo video"
      else host.presence || "Video"
      end
    end

    def self.strip_referral_params(value)
      uri = URI.parse(value)
      return value unless uri.is_a?(URI::HTTP) && uri.host.present?

      params = URI.decode_www_form(uri.query.to_s)
      host = uri.host.to_s.downcase.sub(/\Awww\./, "")
      kept = if youtube_host?(host)
        params.select { |key, _| YOUTUBE_KEEP.include?(key) }
      else
        params.reject { |key, _| tracking_param?(key) }
      end
      uri.query = kept.any? ? URI.encode_www_form(kept) : nil
      uri.to_s
    rescue URI::InvalidURIError
      value
    end

    def self.youtube_host?(host)
      host == "youtu.be" || host.end_with?("youtube.com") || host.end_with?("youtube-nocookie.com")
    end

    def self.tracking_param?(key)
      name = key.to_s.downcase
      TRACKING_PARAMS.include?(name) || name.start_with?("utm_")
    end

    private_class_method :fetch_oembed_title, :oembed_endpoint, :fallback_title,
                         :strip_referral_params, :youtube_host?, :tracking_param?
  end
end
