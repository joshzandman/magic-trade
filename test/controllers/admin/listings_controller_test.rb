require "test_helper"

class Admin::ListingsControllerTest < ActionDispatch::IntegrationTest
  include ActionMailer::TestHelper

  setup do
    @listing = listings(:draft_item)
    @listing.update!(status: "pending")
    @listing.photos.attach(
      io: File.open(sample_photo_path, "rb"),
      filename: "sample.jpg",
      content_type: "image/jpeg"
    ) unless @listing.photos.attached?
  end

  test "approve requires admin" do
    sign_in_as users(:seller)
    post approve_admin_listing_url(@listing), params: { category: "cards" }
    assert_redirected_to root_url
    assert @listing.reload.pending?
  end

  test "admin can approve pending listing" do
    sign_in_as users(:admin)
    assert_emails 1 do
      post approve_admin_listing_url(@listing), params: { category: "cards" }
    end
    email = ActionMailer::Base.deliveries.last
    assert_equal [ @listing.user.email_address ], email.to
    assert_match(/live/i, email.subject)
    assert_redirected_to admin_root_url
    assert @listing.reload.active?
    assert @listing.published_at.present?
    assert_equal "cards", @listing.category
    assert_match(/Approved/i, flash[:notice].to_s)
    assert LiveEvent.exists?(kind: "listing", actor: @listing.user)
  end

  test "admin approve requires a category" do
    sign_in_as users(:admin)
    post approve_admin_listing_url(@listing)
    assert_redirected_to admin_root_url
    assert @listing.reload.pending?
    assert_match(/category/i, flash[:alert].to_s)
  end

  test "dashboard approve form includes a category picker" do
    sign_in_as users(:admin)
    get admin_root_url
    assert_response :success
    assert_select "form[action=?]", approve_admin_listing_path(@listing) do
      assert_select "select[name=category][required]"
      assert_select "option[value=cards]", text: "Cards"
      assert_select "option[value=other]", text: "Other"
    end
  end

  test "admin can set a category on a live listing" do
    listing = listings(:active_wand)
    sign_in_as users(:admin)
    post categorize_admin_listing_url(listing), params: { category: "mentalism" }
    assert_redirected_to listing_url(listing)
    assert_equal "mentalism", listing.reload.category
  end

  test "admin can reject pending listing" do
    sign_in_as users(:admin)
    post reject_admin_listing_url(@listing)
    assert_redirected_to admin_root_url
    assert @listing.reload.draft?
    assert_match(/Rejected/i, flash[:notice].to_s)
  end

  test "admin reject form includes a message field" do
    sign_in_as users(:admin)
    get admin_root_url
    assert_response :success
    assert_select "form[action=?]", reject_admin_listing_path(@listing) do
      assert_select "textarea[name=reason][required]"
    end

    get listing_url(@listing)
    assert_response :success
    assert_select "form[action=?]", reject_admin_listing_path(@listing) do
      assert_select "textarea[name=reason][required]"
    end
  end

  test "admin reject sends the message to the seller" do
    sign_in_as users(:admin)
    assert_emails 1 do
      post reject_admin_listing_url(@listing), params: { reason: "Please add closer photos of the wear." }
    end
    assert_redirected_to admin_root_url
    assert @listing.reload.draft?

    email = ActionMailer::Base.deliveries.last
    assert_equal [ @listing.user.email_address ], email.to
    assert_match(/needs changes/i, email.subject)
    assert_match "Please add closer photos of the wear.", email.body.encoded

    note = @listing.user.notifications.where(kind: "system").order(:id).last
    assert_match(/Not approved/i, note.title)
    assert_match(/closer photos/i, note.body)
  end

  test "dashboard shows pending queue" do
    sign_in_as users(:admin)
    get admin_root_url
    assert_response :success
    assert_match "Pending approval", response.body
    assert_match @listing.title, response.body
    assert_match approve_admin_listing_path(@listing), response.body
  end

  test "feature requires admin" do
    listing = listings(:active_wand)
    sign_in_as users(:seller)
    post feature_admin_listing_url(listing)
    assert_redirected_to root_url
    assert_not listing.reload.featured?
  end

  test "admin can feature and unfeature any listing" do
    listing = listings(:active_wand)
    sign_in_as users(:admin)

    post feature_admin_listing_url(listing)
    assert listing.reload.featured?
    assert_redirected_to listing_url(listing)
    assert_match(/featured/i, flash[:notice].to_s)

    post unfeature_admin_listing_url(listing)
    assert_not listing.reload.featured?
    assert_match(/no longer featured/i, flash[:notice].to_s)
  end

  test "admin cannot feature a sold listing" do
    listing = listings(:sold_item)
    sign_in_as users(:admin)

    post feature_admin_listing_url(listing)
    assert_not listing.reload.featured?
    assert_redirected_to listing_url(listing)
    assert_match(/sold/i, flash[:alert].to_s)
  end

  test "featuring a listing replaces the previous featured listing" do
    previous = listings(:active_wand)
    previous.update!(featured: true)
    replacement = listings(:cheap_silks)
    sign_in_as users(:admin)

    post feature_admin_listing_url(replacement)

    assert replacement.reload.featured?
    assert_not previous.reload.featured?
    assert_equal 1, Listing.where(featured: true).count
  end

  test "return to draft requires admin" do
    listing = listings(:active_wand)
    sign_in_as users(:seller)
    post return_to_draft_admin_listing_url(listing)
    assert_redirected_to root_url
    assert listing.reload.active?
  end

  test "admin can send a live listing to draft" do
    listing = listings(:active_wand)
    sign_in_as users(:admin)

    assert_emails 1 do
      post return_to_draft_admin_listing_url(listing), params: { reason: "Needs a clearer title." }
    end

    assert_redirected_to listing_url(listing)
    assert listing.reload.draft?
    assert_match(/draft/i, flash[:notice].to_s)
    email = ActionMailer::Base.deliveries.last
    assert_match "Needs a clearer title.", email.body.encoded
  end

  test "admin can send a removed listing to draft" do
    listing = listings(:cheap_silks)
    listing.soft_remove!
    sign_in_as users(:admin)

    post return_to_draft_admin_listing_url(listing)
    assert listing.reload.draft?
  end

  test "admin cannot send a sold listing to draft" do
    listing = listings(:sold_item)
    sign_in_as users(:admin)

    post return_to_draft_admin_listing_url(listing)
    assert listing.reload.sold?
    assert_redirected_to listing_url(listing)
    assert_match(/sold/i, flash[:alert].to_s)
  end

  test "admin cannot send an existing draft to draft" do
    listing = listings(:cheap_silks)
    listing.update!(status: "draft")
    sign_in_as users(:admin)

    post return_to_draft_admin_listing_url(listing)
    assert listing.reload.draft?
    assert_match(/already a draft/i, flash[:alert].to_s)
  end

  test "rare requires admin" do
    listing = listings(:active_wand)
    sign_in_as users(:seller)
    post rare_admin_listing_url(listing)
    assert_redirected_to root_url
    assert_not listing.reload.rare?
  end

  test "admin can mark and unmark any listing as rare" do
    first = listings(:active_wand)
    second = listings(:cheap_silks)
    sign_in_as users(:admin)

    post rare_admin_listing_url(first)
    post rare_admin_listing_url(second)
    assert first.reload.rare?
    assert second.reload.rare?

    post unrare_admin_listing_url(first)
    assert_not first.reload.rare?
    assert second.reload.rare?
    assert_match(/no longer rare/i, flash[:notice].to_s)
  end
end
