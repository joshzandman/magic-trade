# frozen_string_literal: true

require "test_helper"

class Paypal::ClientOauthTest < ActiveSupport::TestCase
  test "oauth failure includes mode, host, and PayPal error" do
    previous_mode = ENV["PAYPAL_MODE"]
    previous_id = ENV["PAYPAL_CLIENT_ID"]
    previous_secret = ENV["PAYPAL_CLIENT_SECRET"]
    ENV["PAYPAL_MODE"] = "sandbox"
    ENV["PAYPAL_CLIENT_ID"] = "test-client-id"
    ENV["PAYPAL_CLIENT_SECRET"] = "test-client-secret"

    response = Net::HTTPUnauthorized.new("1.1", "401", "Unauthorized")
    response.define_singleton_method(:body) do
      { "error" => "invalid_client", "error_description" => "Client Authentication failed" }.to_json
    end

    http = Object.new
    http.define_singleton_method(:use_ssl=) { |_| }
    http.define_singleton_method(:request) { |_| response }
    original_new = Net::HTTP.method(:new)
    Net::HTTP.define_singleton_method(:new) { |*_args, **_kwargs| http }
    begin
      error = assert_raises Paypal::Client::Error do
        Paypal::Client.new.access_token
      end
      assert_equal "401", error.status
      assert_match(/sandbox/, error.message)
      assert_match(/api-m\.sandbox\.paypal\.com/, error.message)
      assert_match(/invalid_client/, error.message)
      assert_match(/Client Authentication failed/, error.message)
    ensure
      Net::HTTP.define_singleton_method(:new) do |*args, **kwargs, &block|
        original_new.call(*args, **kwargs, &block)
      end
    end
  ensure
    previous_mode.nil? ? ENV.delete("PAYPAL_MODE") : ENV["PAYPAL_MODE"] = previous_mode
    previous_id.nil? ? ENV.delete("PAYPAL_CLIENT_ID") : ENV["PAYPAL_CLIENT_ID"] = previous_id
    previous_secret.nil? ? ENV.delete("PAYPAL_CLIENT_SECRET") : ENV["PAYPAL_CLIENT_SECRET"] = previous_secret
  end
end
