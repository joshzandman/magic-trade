require "test_helper"

class LiveEventTest < ActiveSupport::TestCase
  test "record! stores a sanitized internal path" do
    event = LiveEvent.record!(
      kind: "signup",
      title: "Demo Buyer joined",
      body: "buyer@example.com",
      url: "/admin/users/1",
      actor: users(:buyer)
    )

    assert_equal "signup", event.kind
    assert_equal "Joined", event.kind_label
    assert_equal "/admin/users/1", event.internal_url
  end

  test "drops external urls" do
    event = LiveEvent.record!(kind: "flag", title: "Flagged", url: "https://evil.test")
    assert_nil event.url
    assert_nil event.internal_url
  end

  test "keeps only the latest 20 events" do
    assert_equal 20, LiveEvent::KEEP

    21.times do |i|
      LiveEvent.record!(kind: "signup", title: "Event #{i}")
    end

    assert_equal 20, LiveEvent.count
    assert_not LiveEvent.exists?(title: "Event 0")
    assert LiveEvent.exists?(title: "Event 20")
  end
end
