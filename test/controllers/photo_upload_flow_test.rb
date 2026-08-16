require "test_helper"

# Photo upload behavior:
# - NEW listings: no DB row until save; photos submit with the form
# - EDIT listings: immediate upload to the existing record + turbo panel preview
class PhotoUploadFlowTest < ActionDispatch::IntegrationTest
  setup do
    @seller = users(:seller)
    sign_in_as @seller
  end

  test "sell new does not create a database record" do
    assert_no_difference "Listing.count" do
      3.times { get new_listing_url }
    end
    assert_response :success
    assert_match "Choose photos", response.body
    assert_select "[data-controller='pending-photos']"
    assert_select "[data-pending-photos-target=dropzone]"
    assert_match "Drag photos here", response.body
    assert_select "input[type=file][name='listing[photos][]']"
  end

  test "visiting sell purges abandoned empty draft shells" do
    shell = @seller.listings.new(
      title: "",
      condition: "good",
      currency: "USD",
      status: "draft",
      price_cents: nil
    )
    shell.save!(validate: false)
    real_draft = listings(:draft_item)

    assert_difference "Listing.count", -1 do
      get new_listing_url
    end

    assert_response :success
    assert_not Listing.exists?(shell.id)
    assert Listing.exists?(real_draft.id)
  end

  test "create listing with photos attaches on save only" do
    assert_difference "Listing.count", 1 do
      post listings_url, params: {
        listing: {
          title: "Fresh effect",
          description: "Nice",
          condition: "good",
          price_dollars: "40.00",
          publish: "0",
          photos: [ sample_photo_upload ]
        }
      }
    end

    listing = Listing.order(:id).last
    assert_equal "draft", listing.status
    assert listing.photos.attached?
    assert_redirected_to listing_url(listing)
  end

  test "edit page wires external multipart upload form to file input" do
    listing = listings(:draft_item)
    listing.photos.purge if listing.photos.attached?

    get edit_listing_url(listing)
    assert_response :success

    upload_form_id = ActionView::RecordIdentifier.dom_id(listing, :photos_upload)

    assert_select "form##{upload_form_id}", 1
    assert_select "form##{upload_form_id}[action=?]", listing_photos_path(listing)
    assert_select "form##{upload_form_id}[enctype=?]", "multipart/form-data"

    assert_select "#listing_photos_panel input[type=file][name='photos[]'][form=?]", upload_form_id, 1
    assert_select "#listing_photos_panel [data-controller='file-upload'][data-file-upload-form-id-value=?]", upload_form_id, 1
    assert_select "#listing_photos_panel [data-file-upload-target=dropzone]"
    assert_match "Drag photos here", response.body
    assert_select "form.listing-show.listing-form"
    assert_select "form.listing-theme.listing-show"
    assert_select ".listing-show-detail"
    assert_select ".listing-form-title"
  end

  test "uploading a photo on edit persists and previews via turbo stream" do
    listing = listings(:draft_item)
    listing.photos.purge if listing.photos.attached?
    title_before = listing.title

    assert_difference -> { listing.reload.photos.attachments.count }, 1 do
      post listing_photos_path(listing),
           params: { photos: [ sample_photo_upload ] },
           as: :turbo_stream
    end

    assert_response :success
    assert_equal "text/vnd.turbo-stream.html", response.media_type
    assert_includes response.body, 'target="listing_photos_panel"'
    assert_includes response.body, "Photo 1"
    assert_includes response.body, "Cover image"
    assert_includes response.body, "Drag photos here"
    assert_includes response.body, "photo-manager"
    assert_match(/<img[^>]+src=/, response.body)

    listing.reload
    assert listing.photos.attached?
    assert_equal title_before, listing.title
  end

  test "html multipart post on edit attaches photo and shows preview" do
    listing = listings(:draft_item)
    listing.photos.purge if listing.photos.attached?

    post listing_photos_path(listing), params: { photos: [ sample_photo_upload ] }
    assert_redirected_to edit_listing_url(listing)
    follow_redirect!

    assert_response :success
    assert listing.reload.photos.attached?
    assert_select "#listing_photos_panel img", minimum: 1
    assert_match "Photo 1", response.body
  end

  test "upload on edit does not change title description or price" do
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

  test "second photo upload on edit shows photo 2 in panel" do
    listing = listings(:draft_item)
    listing.photos.purge if listing.photos.attached?

    post listing_photos_path(listing), params: { photos: [ sample_photo_upload ] }, as: :turbo_stream
    assert listing.reload.photos.attachments.count >= 1

    post listing_photos_path(listing), params: { photos: [ sample_photo_upload ] }, as: :turbo_stream
    assert_response :success
    assert_operator listing.reload.photos.attachments.count, :>=, 2
    assert_includes response.body, "Photo 2"
  end
end
