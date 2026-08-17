require "test_helper"

class Listings::DemoVideoTest < ActiveSupport::TestCase
  test "normalize adds https and strips space" do
    assert_equal "https://youtu.be/abc", Listings::DemoVideo.normalize("  youtu.be/abc  ")
    assert_nil Listings::DemoVideo.normalize(" ")
  end

  test "normalize strips referral and tracking params" do
    assert_equal "https://youtu.be/abc",
                 Listings::DemoVideo.normalize("https://youtu.be/abc?si=REFERRALCODE")
    assert_equal "https://www.youtube.com/watch?v=abc",
                 Listings::DemoVideo.normalize("https://www.youtube.com/watch?v=abc&si=xyz&feature=share&ab_channel=Magic")
    assert_equal "https://www.youtube.com/watch?v=abc&t=30",
                 Listings::DemoVideo.normalize("https://www.youtube.com/watch?v=abc&t=30&utm_source=twitter&fbclid=Iw")
    assert_equal "https://vimeo.com/123",
                 Listings::DemoVideo.normalize("https://vimeo.com/123?ref=share&utm_campaign=creator")
  end

  test "href only allows http urls" do
    assert_equal "https://www.youtube.com/watch?v=abc",
                 Listings::DemoVideo.href("https://www.youtube.com/watch?v=abc")
    assert_nil Listings::DemoVideo.href("javascript:alert(1)")
    assert_nil Listings::DemoVideo.href("/local")
  end

  test "title for a non-oembed host uses the host name" do
    assert_equal "example.com", Listings::DemoVideo.title_for("https://example.com/clip")
  end

  test "youtube urls fall back to a host label when oembed is skipped" do
    assert_equal "YouTube video", Listings::DemoVideo.title_for("https://youtu.be/abc")
    assert_equal "Vimeo video", Listings::DemoVideo.title_for("https://vimeo.com/123")
  end
end
