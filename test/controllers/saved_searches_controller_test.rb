require "test_helper"

class SavedSearchesControllerTest < ActionDispatch::IntegrationTest
  test "signed-in user can save a search" do
    sign_in_as users(:buyer)

    assert_difference "SavedSearch.count", 1 do
      post saved_searches_url, params: { query: "coins" }
    end

    search = users(:buyer).saved_searches.last
    assert_equal "coins", search.query
    assert_redirected_to search_url(q: "coins")
  end

  test "index lists ISO watches" do
    SavedSearch.create!(user: users(:buyer), query: "thimbles")
    sign_in_as users(:buyer)
    get saved_searches_url
    assert_response :success
    assert_match "In search of", response.body
    assert_match "thimbles", response.body
    assert_match "What are you looking for?", response.body
  end

  test "guest is sent to sign in" do
    post saved_searches_url, params: { query: "cards" }
    assert_redirected_to new_session_url
  end
end
