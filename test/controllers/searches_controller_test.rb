require "test_helper"

class SearchesControllerTest < ActionDispatch::IntegrationTest
  test "index is public" do
    get search_url
    assert_response :success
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
end
