require "test_helper"

class PagesControllerTest < ActionDispatch::IntegrationTest
  test "home" do
    get root_url
    assert_response :success
    assert_match listings(:active_wand).title, response.body
    assert_match "by #{listings(:active_wand).created_by}", response.body
    assert_select "title", text: SeoHelper::DEFAULT_TITLE
    assert_select "meta[name=description][content=?]", SeoHelper::DEFAULT_DESCRIPTION
    assert_select "meta[property='og:image'][content=?]", "#{root_url.chomp('/')}#{SeoHelper::DEFAULT_IMAGE_PATH}"
    assert_select "meta[name='twitter:image'][content=?]", "#{root_url.chomp('/')}#{SeoHelper::DEFAULT_IMAGE_PATH}"
    assert_select "link[rel=canonical][href=?]", root_url
    assert_select "script[type='application/ld+json']", /"@type":"WebSite"/
    assert_select "section.hero-cinematic", text: /A cozy place to buy/
    assert_no_match "USA Only", response.body
    assert_match "Sell your used magic effects and keep 100% of the money!", response.body
    assert_select "a[href=?]", listings_path, text: "Browse listings"
    assert_select "a[href=?]", how_it_works_path, text: "How it works"
    assert_no_match "Community sales", response.body
  end

  test "robots.txt allows public pages and points at the sitemap" do
    get robots_url
    assert_response :success
    assert_match "Disallow: /admin", response.body
    assert_match "Disallow: /listings/new", response.body
    assert_match sitemap_url, response.body
  end

  test "home shows recently sold listings after latest" do
    get root_url
    assert_response :success
    assert_match "Recently sold", response.body
    assert_match listings(:sold_item).title, response.body
    latest_pos = response.body.index("Latest listings")
    sold_pos = response.body.index("Recently sold")
    sold_title_pos = response.body.index(listings(:sold_item).title)
    assert latest_pos < sold_pos
    assert sold_pos < sold_title_pos
    assert_select "a[href=?][aria-label=?]", listing_path(listings(:sold_item)), "#{listings(:sold_item).display_title} (sold)"
  end

  test "home hides recently sold when there are no paid sales" do
    orders(:paid_sale).update_columns(status: "cancelled", paid_at: nil)
    listings(:sold_item).update_columns(status: "removed")

    get root_url
    assert_response :success
    assert_no_match "Recently sold", response.body
    assert_no_match listings(:sold_item).title, response.body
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
