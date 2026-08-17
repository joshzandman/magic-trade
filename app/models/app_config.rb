# Application configuration from ENV.
# Named AppConfig (not MagicTrade::Config) so Zeitwerk reloading doesn't drop it.
module AppConfig
  module_function

  def app_host
    ENV.fetch("APP_HOST", "http://localhost:3000")
  end

  def canonical_host
    URI.parse(app_host).host
  rescue URI::InvalidURIError
    nil
  end

  def paypal_mode
    ENV.fetch("PAYPAL_MODE", "mock").to_s.strip.downcase
  end

  def paypal_mock?
    paypal_mode == "mock"
  end

  def paypal_base_url
    paypal_mode == "live" ? "https://api-m.paypal.com" : "https://api-m.sandbox.paypal.com"
  end

  def paypal_client_id
    ENV["PAYPAL_CLIENT_ID"].to_s.strip.presence
  end

  def paypal_client_secret
    ENV["PAYPAL_CLIENT_SECRET"].to_s.strip.presence
  end

  def paypal_webhook_id
    ENV["PAYPAL_WEBHOOK_ID"]
  end

  # In-app alerts for new listings go to this account
  def admin_notify_email
    ENV.fetch("ADMIN_NOTIFY_EMAIL", "joshzandman@gmail.com")
  end

  def r2_access_key_id
    ENV["CLOUDFLARE_R2_ACCESS_KEY_ID"].to_s.strip
  end

  def r2_secret_access_key
    ENV["CLOUDFLARE_R2_SECRET_ACCESS_KEY"].to_s.strip
  end

  def r2_account_id
    ENV["CLOUDFLARE_R2_ACCOUNT_ID"].to_s.strip
  end

  def r2_bucket
    ENV.fetch("CLOUDFLARE_R2_BUCKET", "magicshire-photos")
  end

  def r2_endpoint
    explicit = ENV["CLOUDFLARE_R2_ENDPOINT"].to_s.strip
    return explicit if explicit.present?
    return if r2_account_id.blank?

    "https://#{r2_account_id}.r2.cloudflarestorage.com"
  end

  def r2_public_url
    ENV["CLOUDFLARE_R2_PUBLIC_URL"].to_s.strip.chomp("/")
  end

  def r2_configured?
    r2_access_key_id.present? && r2_secret_access_key.present? && r2_endpoint.present?
  end

  # Production uses R2 when credentials are present so Render deploys still boot
  # before the Cloudflare keys are added.
  def active_storage_service
    r2_configured? ? :cloudflare : :local
  end

  # Force a country code (ISO 3166-1 alpha-2) for local geo-restriction testing.
  def geo_country_override
    ENV["GEO_COUNTRY_OVERRIDE"].to_s.strip.upcase.presence
  end

  def unsplash_access_key
    ENV["UNSPLASH_ACCESS_KEY"].to_s.strip
  end
end
