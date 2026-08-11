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
  end

  test "terms" do
    get terms_url
    assert_response :success
    assert_match(/Terms/i, response.body)
  end

  test "privacy" do
    get privacy_url
    assert_response :success
    assert_match(/Privacy/i, response.body)
  end
end
