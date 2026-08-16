require "test_helper"

class SitemapsControllerTest < ActionDispatch::IntegrationTest
  test "sitemap lists public pages and active listings only" do
    get sitemap_url
    assert_response :success
    assert_equal "application/xml; charset=utf-8", response.media_type + "; charset=utf-8"

    assert_match root_url, response.body
    assert_match listings_url, response.body
    assert_match how_it_works_url, response.body
    assert_match listing_url(listings(:active_wand)), response.body
    assert_match listing_url(listings(:cheap_silks)), response.body
    assert_no_match listing_url(listings(:draft_item)), response.body
    assert_no_match listing_url(listings(:sold_item)), response.body
    assert_match user_url(users(:seller)), response.body
  end
end
