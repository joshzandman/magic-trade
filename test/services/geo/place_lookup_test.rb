require "test_helper"

class Geo::PlaceLookupTest < ActiveSupport::TestCase
  test "reads Cloudflare city and region headers" do
    request = ActionDispatch::TestRequest.create
    request.headers["CF-IPCountry"] = "US"
    request.headers["CF-IPCity"] = "Austin"
    request.headers["CF-Region-Code"] = "TX"

    place = Geo::PlaceLookup.for(request)
    assert_equal "US", place[:country_code]
    assert_equal "Austin", place[:city]
    assert_equal "TX", place[:region_code]
  end

  test "abbreviates US state names" do
    assert_equal "TX", Geo::PlaceLookup.state_abbrev("Texas")
    assert_equal "CA", Geo::PlaceLookup.state_abbrev("ca")
    assert_nil Geo::PlaceLookup.state_abbrev("")
  end
end
