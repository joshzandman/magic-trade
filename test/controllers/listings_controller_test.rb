require "test_helper"

class ListingsControllerTest < ActionDispatch::IntegrationTest
  # --- index ---
  test "index is public and lists active only" do
    get listings_url
    assert_response :success
    assert_match listings(:active_wand).title, response.body
    assert_no_match listings(:draft_item).title, response.body
  end

  test "index sorts by price" do
    get listings_url, params: { sort: "price_desc" }
    assert_response :success
    expensive = response.body.index(listings(:expensive_deck).title)
    cheap = response.body.index(listings(:cheap_silks).title)
    assert expensive < cheap
  end

  # --- show ---
  test "show is public" do
    get listing_url(listings(:active_wand))
    assert_response :success
    assert_match listings(:active_wand).title, response.body
  end

  test "guest sees create account CTA instead of buy button" do
    get listing_url(listings(:active_wand))
    assert_response :success
    assert_match "Create an Account to purchase", response.body
    assert_no_match "Buy with PayPal", response.body
    assert_match(/Message seller/, response.body)
    assert_match(/disabled/, response.body)
  end

  test "signed-in buyer sees paypal buy and active message seller" do
    sign_in_as users(:buyer)
    get listing_url(listings(:active_wand))
    assert_response :success
    assert_match "Buy with PayPal", response.body
    assert_no_match "Create an Account to purchase", response.body
    assert_match listing_conversations_path(listings(:active_wand)), response.body
  end

  # --- new ---
  test "new requires authentication" do
    get new_listing_url
    assert_redirected_to new_session_url
  end

  test "new creates a draft shell and opens edit" do
    sign_in_as users(:seller)
    assert_difference "Listing.count", 1 do
      get new_listing_url
    end
    listing = Listing.order(:id).last
    assert_equal "draft", listing.status
    assert_equal users(:seller).id, listing.user_id
    assert_not listing.photos.attached?
    assert_redirected_to edit_listing_url(listing)
    follow_redirect!
    assert_response :success
    assert_match "Choose photos", response.body
  end

  # --- create (legacy POST still works) ---
  test "create draft with photo" do
    sign_in_as users(:seller)
    assert_difference "Listing.count", 1 do
      post listings_url, params: {
        listing: {
          title: "Draft gimmick",
          description: "Not live",
          condition: "good",
          price_dollars: "30.00",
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

  test "create draft without photo is allowed" do
    sign_in_as users(:seller)
    assert_difference "Listing.count", 1 do
      post listings_url, params: {
        listing: {
          title: "No photo yet",
          condition: "good",
          price_dollars: "30.00",
          publish: "0"
        }
      }
    end
    listing = Listing.order(:id).last
    assert_equal "draft", listing.status
    assert_not listing.photos.attached?
    assert_redirected_to listing_url(listing)
  end

  test "create published notifies admin in-app" do
    admin = users(:admin)
    admin.update!(email_address: AppConfig.admin_notify_email)
    seller = users(:other_seller)
    sign_in_as seller

    assert_difference -> { admin.notifications.where(kind: "new_listing").count }, 1 do
      post listings_url, params: {
        listing: {
          title: "Brand new effect for sale",
          description: "Great condition",
          condition: "like_new",
          price_dollars: "42.00",
          publish: "1",
          tos_accepted: "1",
          photos: [ sample_photo_upload ]
        }
      }
    end

    listing = Listing.order(:id).last
    assert_equal "active", listing.status
    assert_equal seller, listing.user
    assert listing.photos.attached?
    assert_redirected_to listing_url(listing)

    note = admin.notifications.where(kind: "new_listing").order(:id).last
    assert_match "Brand new effect for sale", note.title
    assert_equal listing_path(listing), note.url
  end

  test "create publish without photo fails" do
    sign_in_as users(:seller)
    assert_no_difference "Listing.count" do
      post listings_url, params: {
        listing: {
          title: "No photo publish",
          condition: "good",
          price_dollars: "20.00",
          publish: "1",
          tos_accepted: "1"
        }
      }
    end
    assert_response :unprocessable_entity
    assert_match(/photo/i, response.body)
  end

  test "create publish without tos fails" do
    sign_in_as users(:seller)
    assert_no_difference "Listing.count" do
      post listings_url, params: {
        listing: {
          title: "No tos",
          condition: "good",
          price_dollars: "20.00",
          publish: "1",
          tos_accepted: "0",
          photos: [ sample_photo_upload ]
        }
      }
    end
    assert_response :unprocessable_entity
  end

  # --- edit ---
  test "edit requires owner" do
    sign_in_as users(:buyer)
    get edit_listing_url(listings(:active_wand))
    assert_redirected_to listings_url
  end

  test "owner can open edit" do
    sign_in_as users(:seller)
    get edit_listing_url(listings(:active_wand))
    assert_response :success
  end

  test "admin can open edit" do
    sign_in_as users(:admin)
    get edit_listing_url(listings(:active_wand))
    assert_response :success
  end

  # --- update ---
  test "owner can update listing" do
    sign_in_as users(:seller)
    listing = listings(:active_wand)
    patch listing_url(listing), params: {
      listing: {
        title: "Updated wand title",
        description: listing.description,
        condition: "good",
        price_dollars: "45.00",
        publish: "1",
        tos_accepted: "1"
      }
    }
    assert_redirected_to listing_url(listing)
    assert_equal "Updated wand title", listing.reload.title
    assert_equal 4500, listing.price_cents
  end

  test "price-only update does not require tos checkbox" do
    sign_in_as users(:seller)
    listing = listings(:active_wand)
    patch listing_url(listing), params: {
      listing: {
        title: listing.title,
        description: listing.description,
        condition: listing.condition,
        price_dollars: "48.00",
        publish: "1",
        tos_accepted: "0"
      }
    }
    assert_redirected_to listing_url(listing)
    assert_equal 4800, listing.reload.price_cents
  end

  test "title change requires tos checkbox" do
    sign_in_as users(:seller)
    listing = listings(:active_wand)
    patch listing_url(listing), params: {
      listing: {
        title: "Changed title needs tos",
        description: listing.description,
        condition: listing.condition,
        price_dollars: format("%.2f", listing.price_dollars),
        publish: "1",
        tos_accepted: "0"
      }
    }
    assert_response :unprocessable_entity
    assert_not_equal "Changed title needs tos", listing.reload.title
  end

  test "draft to published notifies admin" do
    admin = users(:admin)
    admin.update!(email_address: AppConfig.admin_notify_email)
    sign_in_as users(:seller)
    listing = listings(:draft_item)

    assert_difference -> { admin.notifications.where(kind: "new_listing").count }, 1 do
      patch listing_url(listing), params: {
        listing: {
          title: listing.title,
          description: listing.description,
          condition: listing.condition,
          price_dollars: format("%.2f", listing.price_dollars),
          publish: "1",
          tos_accepted: "0"
        }
      }
    end
    assert_equal "active", listing.reload.status
  end

  test "non owner cannot update" do
    sign_in_as users(:buyer)
    listing = listings(:active_wand)
    patch listing_url(listing), params: {
      listing: { title: "Hacked", condition: "good", price_dollars: "10.00" }
    }
    assert_redirected_to listings_url
    assert_not_equal "Hacked", listing.reload.title
  end

  # --- destroy (soft remove) ---
  test "owner can remove listing" do
    sign_in_as users(:seller)
    listing = listings(:active_wand)
    delete listing_url(listing)
    assert_redirected_to listings_url
    assert_equal "removed", listing.reload.status
    assert Listing.exists?(listing.id)
  end

  test "cannot remove sold listing" do
    sign_in_as users(:seller)
    listing = listings(:sold_item)
    delete listing_url(listing)
    assert_redirected_to edit_listing_url(listing)
    assert_equal "sold", listing.reload.status
  end

  test "sold listing show is hidden from public" do
    get listing_url(listings(:sold_item))
    assert_redirected_to listings_url
  end

  test "sold listing show is hidden from seller" do
    sign_in_as users(:seller)
    get listing_url(listings(:sold_item))
    assert_redirected_to listings_url
  end

  test "admin can view sold listing" do
    sign_in_as users(:admin)
    get listing_url(listings(:sold_item))
    assert_response :success
  end

  test "removed listing show is hidden from public" do
    listing = listings(:active_wand)
    listing.soft_remove!
    get listing_url(listing)
    assert_redirected_to listings_url
  end

  test "non owner cannot remove listing" do
    sign_in_as users(:buyer)
    listing = listings(:active_wand)
    delete listing_url(listing)
    assert_redirected_to listings_url
    assert_equal "active", listing.reload.status
  end
end
