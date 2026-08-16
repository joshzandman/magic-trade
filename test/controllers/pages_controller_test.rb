require "test_helper"

class PagesControllerTest < ActionDispatch::IntegrationTest
  test "home" do
    get root_url
    assert_response :success
    assert_match listings(:active_wand).title, response.body
    assert_select "title", text: SeoHelper::DEFAULT_TITLE
    assert_select "meta[name=description][content=?]", SeoHelper::DEFAULT_DESCRIPTION
    assert_select "link[rel=canonical][href=?]", root_url
    assert_select "script[type='application/ld+json']", /"@type":"WebSite"/
  end

  test "robots.txt allows public pages and points at the sitemap" do
    get robots_url
    assert_response :success
    assert_match "Disallow: /admin", response.body
    assert_match "Disallow: /listings/new", response.body
    assert_match sitemap_url, response.body
  end

  test "home pins featured listings first" do
    featured = listings(:cheap_silks)
    featured.update_columns(featured: true)

    get root_url
    assert_response :success
    featured_pos = response.body.index(featured.title)
    other_pos = response.body.index(listings(:expensive_deck).title)
    assert featured_pos < other_pos
    assert_match "Featured", response.body
  end

  test "how_it_works" do
    get how_it_works_url
    assert_response :success
    assert_match(/How it works/i, response.body)
    assert_match "Buying", response.body
    assert_match "Selling", response.body
    assert_match "Buy or make an offer", response.body
    assert_match "In search of", response.body
    assert_match "Support", response.body
    assert_match "joshzandman", response.body
    assert_match "https://venmo.com/u/joshzandman", response.body
  end

  test "terms" do
    get terms_url
    assert_response :success
    assert_match(/Terms/i, response.body)
    assert_match(/United States/, response.body)
    assert_no_match(/Canada/, response.body)
  end

  test "privacy" do
    get privacy_url
    assert_response :success
    assert_match(/Privacy/i, response.body)
  end
end
