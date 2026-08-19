require "test_helper"

class PresenceTest < ActiveSupport::TestCase
  test "page_label names marketplace pages and listings" do
    listing = listings(:active_wand)
    assert_equal "Home", Presence.page_label("/")
    assert_equal "Browse", Presence.page_label("/listings")
    assert_equal listing.title, Presence.page_label("/listings/#{listing.slug}")
    assert_equal users(:seller).display_name, Presence.page_label("/#{users(:seller).username}")
    assert_equal "Followers", Presence.page_label("/#{users(:seller).username}/followers")
  end

  test "journey only grows when the path changes" do
    presence = Presence.heartbeat!(user: users(:buyer), path: "/listings")
    Presence.heartbeat!(user: users(:buyer), path: "/listings")
    Presence.heartbeat!(user: users(:buyer), path: "/how-it-works")

    assert_equal [ "/listings", "/how-it-works" ], presence.reload.journey_paths
    assert_equal [ "Browse", "How it works" ], presence.journey_labels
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

  test "online order stays put when someone heartbeats again" do
    first = Presence.heartbeat!(user: users(:buyer), path: "/")
    travel 2.seconds
    second = Presence.heartbeat!(user: users(:seller), path: "/listings")
    assert_equal [ second.id, first.id ], Presence.online.map(&:id)

    travel 2.seconds
    Presence.heartbeat!(user: users(:buyer), path: "/")
    assert_equal [ second.id, first.id ], Presence.online.map(&:id)
  end

  test "presence locals include today's unique visit total" do
    Presence.heartbeat!(user: users(:buyer), path: "/")
    Presence.heartbeat!(user: users(:buyer), path: "/listings")
    Presence.heartbeat!(guest_token: "guest-today", path: "/")

    locals = Presence.presence_locals
    assert_equal 1, locals[:member_count]
    assert_equal 1, locals[:guest_count]
    assert_equal 2, locals[:today_visits]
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
