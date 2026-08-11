require "test_helper"

# Covers the Sell → draft shell → immediate photo upload → preview panel flow.
# Regression: blank-title draft shells used to roll back ActiveStorage attaches
# because parent validations failed when the attachment saved the listing.
class PhotoUploadFlowTest < ActionDispatch::IntegrationTest
  setup do
    @seller = users(:seller)
    sign_in_as @seller
  end

  test "edit page wires external multipart upload form to file input" do
    listing = create_blank_draft_shell

    get edit_listing_url(listing)
    assert_response :success

    upload_form_id = ActionView::RecordIdentifier.dom_id(listing, :photos_upload)

    assert_select "form##{upload_form_id}", 1
    assert_select "form##{upload_form_id}[action=?]", listing_photos_path(listing)
    assert_select "form##{upload_form_id}[enctype=?]", "multipart/form-data"
    # authenticity_token is omitted in test (forgery protection disabled)

    assert_select "#listing_photos_panel input[type=file][name='photos[]'][form=?]", upload_form_id, 1
    assert_select "#listing_photos_panel [data-controller='file-upload'][data-file-upload-form-id-value=?]", upload_form_id, 1
    assert_match "No photos yet", response.body
    assert_select "#listing_photos_panel img", count: 0
  end

  test "uploading a photo to a blank draft shell persists and previews via turbo stream" do
    listing = create_blank_draft_shell
    assert_equal "", listing.title
    assert_nil listing.price_cents
    assert_not listing.photos.attached?

    assert_difference -> { listing.reload.photos.attachments.count }, 1 do
      post listing_photos_path(listing),
           params: { photos: [ sample_photo_upload ] },
           as: :turbo_stream
    end

    assert_response :success
    assert_equal "text/vnd.turbo-stream.html", response.media_type

    # Turbo stream replaces the photos panel with a preview
    assert_includes response.body, 'action="replace"'
    assert_includes response.body, 'target="listing_photos_panel"'
    assert_includes response.body, "Photo 1"
    assert_includes response.body, "Cover image"
    assert_match(/<img[^>]+src=/, response.body)
    assert_match(/1 photo uploaded|uploaded/i, response.body)

    listing.reload
    assert listing.photos.attached?
    assert_equal "", listing.title, "photo upload must not rewrite listing fields"
    assert_nil listing.price_cents
  end

  test "html multipart post attaches photo and shows preview on edit" do
    listing = create_blank_draft_shell

    post listing_photos_path(listing), params: { photos: [ sample_photo_upload ] }
    assert_redirected_to edit_listing_url(listing)
    follow_redirect!

    assert_response :success
    assert listing.reload.photos.attached?
    assert_select "#listing_photos_panel img", minimum: 1
    assert_match "Photo 1", response.body
    assert_match "Cover image", response.body
  end

  test "new listing flow creates shell then accepts photo upload" do
    assert_difference "Listing.count", 1 do
      get new_listing_url
    end
    assert_response :redirect

    listing = Listing.find(response.redirect_url[%r{/listings/(\d+)/edit}, 1])
    assert_equal "draft", listing.status
    assert_equal "", listing.title
    assert_not listing.photos.attached?

    follow_redirect!
    assert_response :success
    assert_select "#listing_photos_panel"
    assert_select "form##{ActionView::RecordIdentifier.dom_id(listing, :photos_upload)}"

    assert_difference -> { listing.reload.photos.attachments.count }, 1 do
      post listing_photos_path(listing),
           params: { photos: [ sample_photo_upload ] },
           as: :turbo_stream
    end

    assert_response :success
    assert_includes response.body, "Photo 1"
    assert_match(/<img[^>]+src=/, response.body)
    assert listing.reload.photos.attached?
  end

  test "upload does not change title description or price" do
    listing = listings(:draft_item)
    listing.update_columns(title: "Keep me", description: "Stay", price_cents: 2500)
    listing.photos.purge if listing.photos.attached?

    post listing_photos_path(listing),
         params: { photos: [ sample_photo_upload ] },
         as: :turbo_stream

    listing.reload
    assert_equal "Keep me", listing.title
    assert_equal "Stay", listing.description
    assert_equal 2500, listing.price_cents
    assert listing.photos.attached?
  end

  test "second photo upload shows photo 2 in panel" do
    listing = create_blank_draft_shell

    post listing_photos_path(listing), params: { photos: [ sample_photo_upload ] }, as: :turbo_stream
    assert listing.reload.photos.attachments.count >= 1

    post listing_photos_path(listing), params: { photos: [ sample_photo_upload ] }, as: :turbo_stream
    assert_response :success
    assert_operator listing.reload.photos.attachments.count, :>=, 2
    assert_includes response.body, "Photo 2"
  end

  test "model attach on blank draft shell persists after reload" do
    listing = create_blank_draft_shell

    assert listing.attach_photos_within_limit!([ sample_photo_upload ])
    assert listing.reload.photos.attached?
    assert_operator listing.photos.attachments.count, :>=, 1
  end

  private

  def create_blank_draft_shell
    listing = @seller.listings.new(
      title: "",
      condition: "good",
      currency: "USD",
      status: "draft",
      price_cents: nil
    )
    listing.save!(validate: false)
    listing
  end
end
