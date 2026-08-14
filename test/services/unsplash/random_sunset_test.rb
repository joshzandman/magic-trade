require "test_helper"

class Unsplash::RandomSunsetTest < ActiveSupport::TestCase
  test "parse extracts a safe Unsplash photo" do
    photo = Unsplash::RandomSunset.new.parse(
      "id" => "abc123",
      "urls" => { "raw" => "https://images.unsplash.com/photo-1?ixid=x" },
      "user" => { "name" => "Ada Lovelace", "username" => "ada" },
      "links" => { "download_location" => "https://api.unsplash.com/photos/abc123/download" }
    )

    assert_equal "abc123", photo["id"]
    assert_equal "https://images.unsplash.com/photo-1?ixid=x", photo["image_url"]
    assert_equal "Ada Lovelace", photo["photographer_name"]
    assert_equal "ada", photo["photographer_username"]
  end

  test "parse rejects a non-Unsplash image host" do
    photo = Unsplash::RandomSunset.new.parse(
      "id" => "x",
      "urls" => { "raw" => "https://evil.example/pic.jpg" },
      "user" => { "username" => "x" }
    )

    assert_nil photo
  end

  test "searches Unsplash for dark abstract backgrounds" do
    assert_equal "dark abstract background", Unsplash::RandomSunset::QUERY
    assert_equal "https://api.unsplash.com/search/photos", Unsplash::RandomSunset::API_URL
  end

  test "assign persists a fallback dark abstract without an API key" do
    prior = AppConfig.unsplash_access_key
    ENV["UNSPLASH_ACCESS_KEY"] = ""
    user = users(:seller)
    assert_nil user.unsplash_banner

    Unsplash::RandomSunset.assign!(user)
    user.reload

    assert Unsplash::RandomSunset.allowed_image_url?(user.unsplash_banner["image_url"])
    assert user.unsplash_banner["photographer_name"].present?
  ensure
    ENV["UNSPLASH_ACCESS_KEY"] = prior
  end

  test "choose skips the current photo" do
    first, second = Unsplash::RandomSunset::FALLBACKS.first(2)
    photo = Unsplash::RandomSunset.new.choose([ first, second ], exclude_id: first["id"])

    assert_equal second["id"], photo["id"]
  end

  test "refresh without an API key picks a different fallback" do
    prior = AppConfig.unsplash_access_key
    ENV["UNSPLASH_ACCESS_KEY"] = ""
    user = users(:seller)

    Unsplash::RandomSunset.assign!(user)
    first_id = user.reload.unsplash_banner["id"]

    Unsplash::RandomSunset.assign!(user, force: true)
    assert_not_equal first_id, user.reload.unsplash_banner["id"]
  ensure
    ENV["UNSPLASH_ACCESS_KEY"] = prior
  end

  test "fetch skips the API when the hourly budget is used up" do
    ENV["UNSPLASH_ACCESS_KEY"] = "test-key"
    client = Unsplash::RandomSunset.new
    Rails.cache.write(client.send(:api_budget_key), Unsplash::RandomSunset::API_BUDGET_PER_HOUR)

    assert_nil client.fetch
  ensure
    ENV["UNSPLASH_ACCESS_KEY"] = ""
    Rails.cache.clear
  end

  test "resized url stays on the Unsplash CDN" do
    url = Unsplash::RandomSunset.resized_url(
      "https://images.unsplash.com/photo-1?ixid=keep",
      width: 1600,
      height: 480
    )

    assert_includes url, "images.unsplash.com"
    assert_includes url, "ixid=keep"
    assert_includes url, "w=1600"
    assert_includes url, "h=480"
  end
end
