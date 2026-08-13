# frozen_string_literal: true

module Geo
  module Restriction
    ALLOWED_COUNTRIES = %w[US CA].freeze
    REGION_LABEL = "the United States and Canada"

    COUNTRY_NAMES = {
      "US" => "United States",
      "CA" => "Canada"
    }.freeze

    module_function

    def allowed_countries
      ALLOWED_COUNTRIES
    end

    def region_label
      REGION_LABEL
    end

    def country_name(code)
      COUNTRY_NAMES[code.to_s.strip.upcase]
    end

    def disabled?
      ActiveModel::Type::Boolean.new.cast(ENV["GEO_RESTRICTION_DISABLED"])
    end

    def allowed_country?(code)
      ALLOWED_COUNTRIES.include?(code.to_s.strip.upcase)
    end

    # Unknown country (blank) is allowed outside production so local/loopback
    # requests keep working. Production fails closed.
    def allowed?(country_code:, fail_closed: Rails.env.production?)
      return true if disabled?

      code = country_code.to_s.strip.upcase
      return allowed_country?(code) if code.present?

      !fail_closed
    end

    def message_for(intent)
      case intent.to_sym
      when :signup
        "Accounts can only be created from #{REGION_LABEL}."
      when :purchase
        "Buying is only available in #{REGION_LABEL}."
      when :sell
        "Selling is only available in #{REGION_LABEL}."
      else
        "MagicShire is only available in #{REGION_LABEL}."
      end
    end
  end
end
