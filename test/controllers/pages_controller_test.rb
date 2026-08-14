require "test_helper"

class PagesControllerTest < ActionDispatch::IntegrationTest
  test "home" do
    get root_url
    assert_response :success
    assert_match "Total paid to sellers", response.body
    assert_match listings(:active_wand).title, response.body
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
