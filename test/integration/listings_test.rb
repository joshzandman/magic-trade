require "test_helper"

class ListingsTest < ActionDispatch::IntegrationTest
  test "browse is public" do
    get listings_url
    assert_response :success
    assert_match "Used ebony wand", response.body
    assert_no_match "Draft only listing", response.body
  end

  test "browse category filters" do
    listings(:active_wand).update_columns(category: "cards")
    listings(:cheap_silks).update_columns(category: "coins")

    get listings_url, params: { category: "cards" }
    assert_response :success
    assert_match "Used ebony wand", response.body
    assert_no_match "Jewel-tone silks", response.body
    assert_no_match "Most expensive", response.body
  end

  test "create draft listing when signed in" do
    sign_in_as users(:seller)
    assert_difference "Listing.count", 1 do
      post listings_url, params: {
        listing: {
          title: "Test gimmick",
          description: "Nice item",
          condition: "good",
          price_dollars: "35.00",
          publish: "0",
          photos: [ sample_photo_upload ]
        }
      }
    end
    listing = Listing.order(:id).last
    assert_equal "draft", listing.status
    assert_redirected_to listing_url(listing)
  end

  test "publish requires paypal and tos checkbox" do
    sign_in_as users(:seller)
    post listings_url, params: {
      listing: {
        title: "Publish me",
        created_by: "Test Creator",
        description: "Ready",
        condition: "good",
        price_dollars: "20.00",
        publish: "1",
        tos_accepted: "0",
        photos: [ sample_photo_upload ]
      }
    }
    assert_response :unprocessable_entity
  end

  test "publish succeeds with tos and photo" do
    sign_in_as users(:seller)
    post listings_url, params: {
      listing: {
        title: "Published gimmick",
        created_by: "Test Creator",
        description: "Ready",
        condition: "like_new",
        price_dollars: "55.00",
        publish: "1",
        tos_accepted: "1",
        photos: [ sample_photo_upload ]
      }
    }
    listing = Listing.order(:id).last
    assert_equal "pending", listing.status
    assert listing.photos.attached?
    assert_redirected_to listing_url(listing)
  end
end
