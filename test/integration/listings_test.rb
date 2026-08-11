require "test_helper"

class ListingsTest < ActionDispatch::IntegrationTest
  test "browse is public" do
    get listings_url
    assert_response :success
    assert_match "Used ebony wand", response.body
    assert_no_match "Draft only listing", response.body
  end

  test "sort by price" do
    get listings_url, params: { sort: "price_desc" }
    assert_response :success
    body = response.body
    expensive_pos = body.index("Marked deck worker")
    cheap_pos = body.index("Jewel-tone silks")
    assert expensive_pos < cheap_pos

    get listings_url, params: { sort: "price_asc" }
    body = response.body
    expensive_pos = body.index("Marked deck worker")
    cheap_pos = body.index("Jewel-tone silks")
    assert cheap_pos < expensive_pos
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
        description: "Ready",
        condition: "like_new",
        price_dollars: "55.00",
        publish: "1",
        tos_accepted: "1",
        photos: [ sample_photo_upload ]
      }
    }
    listing = Listing.order(:id).last
    assert_equal "active", listing.status
    assert listing.photos.attached?
    assert_redirected_to listing_url(listing)
  end
end

