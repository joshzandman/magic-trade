require "test_helper"

class ListingPhotosControllerTest < ActionDispatch::IntegrationTest
  setup do
    @seller = users(:seller)
    @listing = listings(:active_wand)
    @listing.photos.attach(
      io: File.open(sample_photo_path, "rb"),
      filename: "second.jpg",
      content_type: "image/jpeg"
    )
  end

  test "destroy requires auth" do
    photo = @listing.photos.attachments.first
    delete listing_photo_url(@listing, photo)
    assert_redirected_to new_session_url
  end

  test "owner can delete a photo immediately" do
    sign_in_as @seller
    photo = @listing.photos.attachments.order(:id).last
    assert_difference -> { @listing.photos.attachments.count }, -1 do
      delete listing_photo_url(@listing, photo), as: :turbo_stream
    end
    assert_response :success
    assert_not ActiveStorage::Attachment.exists?(photo.id)
  end

  test "cannot delete the last photo" do
    sign_in_as @seller
    @listing.photos.attachments.offset(1).find_each(&:purge)
    only = @listing.photos.attachments.first

    assert_no_difference -> { @listing.photos.attachments.count } do
      delete listing_photo_url(@listing, only), as: :turbo_stream
    end
    assert_response :unprocessable_entity
    assert ActiveStorage::Attachment.exists?(only.id)
  end

  test "non owner cannot delete" do
    sign_in_as users(:buyer)
    photo = @listing.photos.attachments.first
    delete listing_photo_url(@listing, photo)
    assert_redirected_to listings_url
    assert ActiveStorage::Attachment.exists?(photo.id)
  end
end
