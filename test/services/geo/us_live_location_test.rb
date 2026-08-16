require "test_helper"

# Recreates how Admin Live resolves a US visitor's location and pins
# the exact step that falls back to "United States".
class Geo::UsLiveLocationTest < ActiveSupport::TestCase
  setup do
    Geo::PlaceLookup.http_adapter = nil
  end

  teardown do
    Geo::PlaceLookup.http_adapter = nil
  end

  test "US country header without city headers or a public IP stays United States" do
    request = ActionDispatch::TestRequest.create
    request.headers["CF-IPCountry"] = "US"

    ip = Geo::CountryLookup.client_ip_for(request)
    place = Geo::PlaceLookup.for(request)
    presence = Presence.heartbeat!(
      user: users(:buyer),
      path: "/",
      country_code: place[:country_code] || "US",
      city: place[:city],
      region: place[:region_code] || place[:region]
    )

    assert_nil ip, "expected no public client IP (loopback / missing CF-Connecting-IP)"
    assert_equal "US", place[:country_code]
    assert_nil place[:city], "city is missing because there is no CF-IPCity header and no public IP to look up"
    assert_nil place[:region_code]
    assert_nil presence.city
    assert_equal "United States", presence.location_label
  end

  test "US visitor with Cloudflare city headers shows city and state" do
    request = ActionDispatch::TestRequest.create
    request.headers["CF-IPCountry"] = "US"
    request.headers["CF-IPCity"] = "Austin"
    request.headers["CF-Region-Code"] = "TX"

    place = Geo::PlaceLookup.for(request)
    presence = Presence.heartbeat!(
      user: users(:buyer),
      path: "/",
      country_code: place[:country_code],
      city: place[:city],
      region: place[:region_code] || place[:region]
    )

    assert_equal "Austin", place[:city]
    assert_equal "TX", place[:region_code]
    assert_equal "Austin, TX", presence.location_label
  end

  test "US visitor with connecting IP uses geo API city and state" do
    Geo::PlaceLookup.http_adapter = lambda do |url|
      assert_match(%r{\Ahttps://ipwho\.is/8\.8\.8\.8}, url)
      {
        "success" => true,
        "country_code" => "US",
        "city" => "Council Bluffs",
        "region" => "Iowa",
        "region_code" => "IA"
      }
    end

    request = ActionDispatch::TestRequest.create
    request.headers["CF-IPCountry"] = "US"
    request.headers["CF-Connecting-IP"] = "8.8.8.8"

    place = Geo::PlaceLookup.for(request)
    presence = Presence.heartbeat!(
      user: users(:buyer),
      path: "/",
      country_code: place[:country_code],
      city: place[:city],
      region: place[:region_code] || place[:region]
    )

    assert_equal "8.8.8.8", Geo::CountryLookup.client_ip_for(request)
    assert_equal "Council Bluffs", place[:city]
    assert_equal "IA", place[:region_code]
    assert_equal "Council Bluffs, IA", presence.location_label
  end
end
