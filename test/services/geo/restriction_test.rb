# frozen_string_literal: true

require "test_helper"

class Geo::RestrictionTest < ActiveSupport::TestCase
  test "allows US only" do
    assert Geo::Restriction.allowed?(country_code: "US")
    assert Geo::Restriction.allowed_country?("US")
    assert_not Geo::Restriction.allowed?(country_code: "CA")
    assert_not Geo::Restriction.allowed_country?("CA")
  end

  test "rejects other countries" do
    %w[GB CA AU DE].each do |country|
      assert_not Geo::Restriction.allowed?(country_code: country), "expected #{country} to be denied"
      assert_not Geo::Restriction.allowed_country?(country), "expected #{country} to be denied"
    end
  end

  test "blank country is allowed outside production" do
    assert Geo::Restriction.allowed?(country_code: nil)
    assert Geo::Restriction.allowed?(country_code: "")
  end

  test "blank country is denied when failing closed" do
    assert_not Geo::Restriction.allowed?(country_code: nil, fail_closed: true)
  end

  test "disabled env bypasses the restriction" do
    previous = ENV["GEO_RESTRICTION_DISABLED"]
    ENV["GEO_RESTRICTION_DISABLED"] = "1"
    assert Geo::Restriction.allowed?(country_code: "GB")
  ensure
    previous.nil? ? ENV.delete("GEO_RESTRICTION_DISABLED") : ENV["GEO_RESTRICTION_DISABLED"] = previous
  end

  test "messages mention the region" do
    assert_match(/United States/, Geo::Restriction.message_for(:signup))
    assert_no_match(/Canada/, Geo::Restriction.message_for(:signup))
    assert_match(/Buying/, Geo::Restriction.message_for(:purchase))
    assert_match(/Selling/, Geo::Restriction.message_for(:sell))
  end

  test "country_name maps known codes" do
    assert_equal "United States", Geo::Restriction.country_name("US")
    assert_equal "Canada", Geo::Restriction.country_name("ca")
    assert_nil Geo::Restriction.country_name("GB")
  end
end
