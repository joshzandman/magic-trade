require "test_helper"

class SearchesControllerTest < ActionDispatch::IntegrationTest
  test "index is public" do
    get search_url
    assert_response :success
    assert_select "meta[name=robots][content=?]", "noindex, nofollow"
  end

  test "index finds active listings by title" do
    get search_url, params: { q: "wand" }
    assert_response :success
    assert_match listings(:active_wand).title, response.body
    assert_no_match listings(:draft_item).title, response.body
  end

  test "index finds by seller name" do
    get search_url, params: { q: "Demo Seller" }
    assert_response :success
    assert_match listings(:active_wand).title, response.body
  end

  test "suggest returns matching rows" do
    get search_suggest_url, params: { q: "wand" }
    assert_response :success
    assert_match listings(:active_wand).title, response.body
  end

  test "empty search page offers ISO" do
    sign_in_as users(:buyer)
    get search_url
    assert_response :success
    assert_match "In search of", response.body
    assert_match "What are you looking for?", response.body
    assert_no_match "Start typing to search", response.body
  end

  test "suggest empty state offers notify instead of browse all" do
    sign_in_as users(:buyer)
    get search_suggest_url, params: { q: "zzznomatchxyz" }
    assert_response :success
    assert_match "Get notified when this is available", response.body
    assert_no_match "Browse all listings", response.body
  end

  test "suggest empty state sends guests to sign in" do
    get search_suggest_url, params: { q: "zzznomatchxyz" }
    assert_response :success
    assert_match "Get notified when this is available", response.body
    assert_match new_session_path, response.body
    assert_no_match "Browse all listings", response.body
  end

  test "suggest ignores short queries" do
    get search_suggest_url, params: { q: "w" }
    assert_response :success
    assert_no_match listings(:active_wand).title, response.body
  end

  test "does not return sold listings in search" do
    get search_url, params: { q: listings(:sold_item).title.split.first }
    assert_response :success
    # sold_item title is unique enough
    assert_no_match "Already sold hat", response.body
  end

  test "index sorts matching listings by most viewed" do
    listings(:cheap_silks).update_columns(description: "silk magic", views_count: 20)
    listings(:expensive_deck).update_columns(description: "deck magic", views_count: 2)
    listings(:active_wand).update_columns(description: "wand magic", views_count: 9)

    get search_url, params: { q: "magic", sort: "views_desc" }
    assert_response :success
    assert_select "option[value=views_desc][selected]", text: "Most viewed"
    popular = response.body.index(listings(:cheap_silks).title)
    mid = response.body.index(listings(:active_wand).title)
    quiet = response.body.index(listings(:expensive_deck).title)
    assert popular < mid
    assert mid < quiet
  end
end
