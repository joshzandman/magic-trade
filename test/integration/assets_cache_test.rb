require "test_helper"

class AssetsCacheTest < ActionDispatch::IntegrationTest
  test "missing fingerprinted asset is not cacheable" do
    get "/assets/missing-stylesheet-does-not-exist.css"
    assert_response :not_found
    cache = response.headers["Cache-Control"].to_s
    assert_match(/no-store/, cache)
    assert_equal "no-store", response.headers["CDN-Cache-Control"]
  end
end
