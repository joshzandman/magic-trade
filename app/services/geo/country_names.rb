# frozen_string_literal: true

module Geo
  module CountryNames
    NAMES = {
      "US" => "United States",
      "CA" => "Canada",
      "GB" => "United Kingdom",
      "AU" => "Australia",
      "NZ" => "New Zealand",
      "IE" => "Ireland",
      "DE" => "Germany",
      "FR" => "France",
      "ES" => "Spain",
      "IT" => "Italy",
      "NL" => "Netherlands",
      "BE" => "Belgium",
      "CH" => "Switzerland",
      "AT" => "Austria",
      "SE" => "Sweden",
      "NO" => "Norway",
      "DK" => "Denmark",
      "FI" => "Finland",
      "PT" => "Portugal",
      "PL" => "Poland",
      "MX" => "Mexico",
      "BR" => "Brazil",
      "AR" => "Argentina",
      "CL" => "Chile",
      "CO" => "Colombia",
      "JP" => "Japan",
      "KR" => "South Korea",
      "CN" => "China",
      "IN" => "India",
      "SG" => "Singapore",
      "HK" => "Hong Kong",
      "TW" => "Taiwan",
      "PH" => "Philippines",
      "TH" => "Thailand",
      "VN" => "Vietnam",
      "MY" => "Malaysia",
      "ID" => "Indonesia",
      "ZA" => "South Africa",
      "IL" => "Israel",
      "AE" => "United Arab Emirates",
      "SA" => "Saudi Arabia"
    }.freeze

    module_function

    def name_for(code)
      key = code.to_s.strip.upcase
      return if key.blank?

      NAMES[key] || key
    end
  end
end
