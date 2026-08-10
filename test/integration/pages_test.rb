require "test_helper"

class PagesTest < ActionDispatch::IntegrationTest
  test "home shows total traded" do
    get root_url
    assert_response :success
    assert_match "Total paid to sellers", response.body
    assert_match "$50.00", response.body
  end

  test "how it works is public" do
    get how_it_works_url
    assert_response :success
  end

  test "terms and privacy" do
    get terms_url
    assert_response :success
    get privacy_url
    assert_response :success
  end
end
