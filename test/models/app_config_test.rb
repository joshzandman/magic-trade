# frozen_string_literal: true

require "test_helper"

class AppConfigTest < ActiveSupport::TestCase
  setup do
    @original = {
      "CLOUDFLARE_R2_ACCOUNT_ID" => ENV["CLOUDFLARE_R2_ACCOUNT_ID"],
      "CLOUDFLARE_R2_ACCESS_KEY_ID" => ENV["CLOUDFLARE_R2_ACCESS_KEY_ID"],
      "CLOUDFLARE_R2_SECRET_ACCESS_KEY" => ENV["CLOUDFLARE_R2_SECRET_ACCESS_KEY"],
      "CLOUDFLARE_R2_BUCKET" => ENV["CLOUDFLARE_R2_BUCKET"],
      "CLOUDFLARE_R2_ENDPOINT" => ENV["CLOUDFLARE_R2_ENDPOINT"],
      "CLOUDFLARE_R2_PUBLIC_URL" => ENV["CLOUDFLARE_R2_PUBLIC_URL"]
    }
    @original.each_key { |key| ENV.delete(key) }
  end

  teardown do
    @original.each { |key, value| value.nil? ? ENV.delete(key) : ENV[key] = value }
  end

  test "r2 is not configured without credentials" do
    assert_not AppConfig.r2_configured?
    assert_equal :local, AppConfig.active_storage_service
    assert_equal "magicshire-photos", AppConfig.r2_bucket
  end

  test "r2 is configured when account and keys are present" do
    ENV["CLOUDFLARE_R2_ACCOUNT_ID"] = "acct123"
    ENV["CLOUDFLARE_R2_ACCESS_KEY_ID"] = "key"
    ENV["CLOUDFLARE_R2_SECRET_ACCESS_KEY"] = "secret"

    assert AppConfig.r2_configured?
    assert_equal :cloudflare, AppConfig.active_storage_service
    assert_equal "https://acct123.r2.cloudflarestorage.com", AppConfig.r2_endpoint
  end

  test "explicit endpoint wins over account id" do
    ENV["CLOUDFLARE_R2_ACCOUNT_ID"] = "acct123"
    ENV["CLOUDFLARE_R2_ENDPOINT"] = "https://custom.example/r2"

    assert_equal "https://custom.example/r2", AppConfig.r2_endpoint
  end

  test "geo_country_override is an uppercase country code" do
    previous = ENV["GEO_COUNTRY_OVERRIDE"]
    ENV["GEO_COUNTRY_OVERRIDE"] = "ca"
    assert_equal "CA", AppConfig.geo_country_override
  ensure
    previous.nil? ? ENV.delete("GEO_COUNTRY_OVERRIDE") : ENV["GEO_COUNTRY_OVERRIDE"] = previous
  end

  test "canonical_host is parsed from APP_HOST" do
    previous = ENV["APP_HOST"]
    ENV["APP_HOST"] = "https://magicshire.com"
    assert_equal "magicshire.com", AppConfig.canonical_host
  ensure
    previous.nil? ? ENV.delete("APP_HOST") : ENV["APP_HOST"] = previous
  end

  test "paypal_mode is stripped and downcased" do
    previous = ENV["PAYPAL_MODE"]
    ENV["PAYPAL_MODE"] = " LIVE "
    assert_equal "live", AppConfig.paypal_mode
    assert_equal "https://api-m.paypal.com", AppConfig.paypal_base_url
  ensure
    previous.nil? ? ENV.delete("PAYPAL_MODE") : ENV["PAYPAL_MODE"] = previous
  end

  test "paypal credentials strip whitespace" do
    previous_id = ENV["PAYPAL_CLIENT_ID"]
    previous_secret = ENV["PAYPAL_CLIENT_SECRET"]
    ENV["PAYPAL_CLIENT_ID"] = "  abc123  "
    ENV["PAYPAL_CLIENT_SECRET"] = "  secret  \n"
    assert_equal "abc123", AppConfig.paypal_client_id
    assert_equal "secret", AppConfig.paypal_client_secret
  ensure
    previous_id.nil? ? ENV.delete("PAYPAL_CLIENT_ID") : ENV["PAYPAL_CLIENT_ID"] = previous_id
    previous_secret.nil? ? ENV.delete("PAYPAL_CLIENT_SECRET") : ENV["PAYPAL_CLIENT_SECRET"] = previous_secret
  end

  test "partial credentials are not configured" do
    ENV["CLOUDFLARE_R2_ACCESS_KEY_ID"] = "key"

    assert_not AppConfig.r2_configured?
    assert_equal :local, AppConfig.active_storage_service
  end
end
