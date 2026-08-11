# Application configuration from ENV.
# Named AppConfig (not MagicTrade::Config) so Zeitwerk reloading doesn't drop it.
module AppConfig
  module_function

  def app_host
    ENV.fetch("APP_HOST", "http://localhost:3000")
  end

  def paypal_mode
    ENV.fetch("PAYPAL_MODE", "mock")
  end

  def paypal_mock?
    paypal_mode == "mock"
  end

  def paypal_base_url
    paypal_mode == "live" ? "https://api-m.paypal.com" : "https://api-m.sandbox.paypal.com"
  end

  def paypal_client_id
    ENV["PAYPAL_CLIENT_ID"]
  end

  def paypal_client_secret
    ENV["PAYPAL_CLIENT_SECRET"]
  end

  def paypal_webhook_id
    ENV["PAYPAL_WEBHOOK_ID"]
  end

  def shopify_mode
    ENV.fetch("SHOPIFY_MODE", "mock")
  end

  def shopify_mock?
    shopify_mode == "mock"
  end

  def shopify_shop_domain
    ENV["SHOPIFY_SHOP_DOMAIN"]
  end

  def shopify_admin_access_token
    ENV["SHOPIFY_ADMIN_ACCESS_TOKEN"]
  end

  def shopify_api_version
    ENV.fetch("SHOPIFY_API_VERSION", "2024-10")
  end

  # In-app alerts for new listings go to this account
  def admin_notify_email
    ENV.fetch("ADMIN_NOTIFY_EMAIL", "joshzandman@gmail.com")
  end
end
