require "test_helper"

class PresenceTest < ActiveSupport::TestCase
  test "page_label names marketplace pages and listings" do
    listing = listings(:active_wand)
    assert_equal "Home", Presence.page_label("/")
    assert_equal "Browse", Presence.page_label("/listings")
    assert_equal listing.title, Presence.page_label("/listings/#{listing.slug}")
    assert_equal users(:seller).display_name, Presence.page_label("/#{users(:seller).username}")
  end

  test "journey only grows when the path changes" do
    presence = Presence.heartbeat!(user: users(:buyer), path: "/listings")
    Presence.heartbeat!(user: users(:buyer), path: "/listings")
    Presence.heartbeat!(user: users(:buyer), path: "/how-it-works")

    assert_equal [ "/listings", "/how-it-works" ], presence.reload.journey_paths
    assert_equal [ "Browse", "How it works" ], presence.journey_labels
    assert_equal [ "Browse", "How it works" ], presence.journey_endpoint_labels
  end

  test "journey breadcrumb keeps only the entry and current page" do
    Presence.heartbeat!(user: users(:buyer), path: "/")
    Presence.heartbeat!(user: users(:buyer), path: "/listings")
    presence = Presence.heartbeat!(user: users(:buyer), path: "/how-it-works")

    assert_equal [ "/", "/listings", "/how-it-works" ], presence.journey_paths
    assert_equal [ "Home", "How it works" ], presence.journey_endpoint_labels
  end

  test "US location shows city and state instead of country" do
    presence = Presence.heartbeat!(
      user: users(:buyer),
      path: "/",
      country_code: "US",
      city: "Austin",
      region: "TX"
    )
    assert_equal "Austin, TX", presence.location_label

    presence.update_columns(city: "Austin", region: "Texas")
    assert_equal "Austin, TX", presence.reload.location_label
  end

  test "non-US location stays the country name" do
    presence = Presence.heartbeat!(
      user: users(:buyer),
      path: "/",
      country_code: "CA",
      city: "Toronto",
      region: "ON"
    )
    assert_equal "Canada", presence.location_label
  end
end
