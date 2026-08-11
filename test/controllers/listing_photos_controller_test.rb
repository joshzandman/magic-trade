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

  test "create requires auth" do
    post listing_photos_url(@listing), params: { photos: [ sample_photo_upload ] }
    assert_redirected_to new_session_url
  end

  test "owner can upload a photo immediately without changing listing fields" do
    sign_in_as @seller
    draft = listings(:draft_item)
    title_before = draft.title

    assert_difference -> { draft.photos.attachments.count }, 1 do
      post listing_photos_url(draft),
           params: { photos: [ sample_photo_upload ] },
           as: :turbo_stream
    end

    assert_response :success
    assert_equal title_before, draft.reload.title
    assert draft.photos.attached?
  end

  test "upload respects max photo limit" do
    sign_in_as @seller
    listing = listings(:active_wand)
    # active_wand already has fixture photo + setup second photo
    listing.photos.attach(
      io: File.open(sample_photo_path, "rb"),
      filename: "third.jpg",
      content_type: "image/jpeg"
    )
    assert_equal Listing::MAX_PHOTOS, listing.photos.attachments.count

    assert_no_difference -> { listing.photos.attachments.count } do
      post listing_photos_url(listing),
           params: { photos: [ sample_photo_upload ] },
           as: :turbo_stream
    end
    assert_response :unprocessable_entity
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

  test "cannot delete the last photo on active listing" do
    sign_in_as @seller
    @listing.photos.attachments.offset(1).find_each(&:purge)
    only = @listing.photos.attachments.first

    assert_no_difference -> { @listing.photos.attachments.count } do
      delete listing_photo_url(@listing, only), as: :turbo_stream
    end
    assert_response :unprocessable_entity
    assert ActiveStorage::Attachment.exists?(only.id)
  end

  test "draft can delete the last photo" do
    sign_in_as @seller
    draft = listings(:draft_item)
    draft.photos.attachments.offset(1).find_each(&:purge) if draft.photos.attachments.count > 1
    only = draft.photos.attachments.first

    assert_difference -> { draft.photos.attachments.count }, -1 do
      delete listing_photo_url(draft, only), as: :turbo_stream
    end
    assert_response :success
    assert_not draft.reload.photos.attached?
  end

  test "non owner cannot delete" do
    sign_in_as users(:buyer)
    photo = @listing.photos.attachments.first
    delete listing_photo_url(@listing, photo)
    assert_redirected_to listings_url
    assert ActiveStorage::Attachment.exists?(photo.id)
  end
end
