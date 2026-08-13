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
end
