# frozen_string_literal: true

require "test_helper"

class Geo::CountryLookupTest < ActiveSupport::TestCase
  test "reads Cloudflare country header" do
    request = ActionDispatch::TestRequest.create
    request.headers["CF-IPCountry"] = "CA"

    assert_equal "CA", Geo::CountryLookup.code_for(request)
  end

  test "ignores unknown Cloudflare sentinels" do
    request = ActionDispatch::TestRequest.create
    request.headers["CF-IPCountry"] = "XX"

    assert_nil Geo::CountryLookup.code_for(request)
  end

  test "does not look up loopback or unspecified IPs" do
    request = ActionDispatch::TestRequest.create
    assert_nil Geo::CountryLookup.code_for(request)
  end

  test "override env wins over headers" do
    request = ActionDispatch::TestRequest.create
    request.headers["CF-IPCountry"] = "US"
    previous = ENV["GEO_COUNTRY_OVERRIDE"]
    ENV["GEO_COUNTRY_OVERRIDE"] = "GB"

    assert_equal "GB", Geo::CountryLookup.code_for(request)
  ensure
    previous.nil? ? ENV.delete("GEO_COUNTRY_OVERRIDE") : ENV["GEO_COUNTRY_OVERRIDE"] = previous
  end

  test "normalize_code rejects junk" do
    assert_nil Geo::CountryLookup.normalize_code("USA")
    assert_nil Geo::CountryLookup.normalize_code("T1")
    assert_equal "US", Geo::CountryLookup.normalize_code("us")
  end
end
