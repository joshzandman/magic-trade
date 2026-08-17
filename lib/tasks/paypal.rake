# frozen_string_literal: true

namespace :paypal do
  desc "Check PayPal env + OAuth without printing secrets"
  task diagnose: :environment do
    id = AppConfig.paypal_client_id.to_s
    secret = AppConfig.paypal_client_secret.to_s
    raw_id = ENV["PAYPAL_CLIENT_ID"].to_s
    raw_secret = ENV["PAYPAL_CLIENT_SECRET"].to_s

    puts "mode=#{AppConfig.paypal_mode}"
    puts "base_url=#{AppConfig.paypal_base_url}"
    puts "client_id=#{id.present? ? "#{id.length} chars, starts #{id[0, 6]}" : "(missing)"}"
    puts "client_secret=#{secret.present? ? "#{secret.length} chars" : "(missing)"}"
    puts "whitespace_in_raw_id=#{raw_id != raw_id.strip}"
    puts "whitespace_in_raw_secret=#{raw_secret != raw_secret.strip}"

    unless %w[sandbox live].include?(AppConfig.paypal_mode)
      puts "oauth=skipped (#{AppConfig.paypal_mode.inspect} mode)"
      next
    end

    token = Paypal::Client.new.access_token
    puts "oauth=ok token_len=#{token.to_s.length}"
  rescue Paypal::Client::Error => e
    puts "oauth=FAIL status=#{e.status} #{e.message}"
    exit 1
  end
end
