require "test_helper"

class ListingsControllerTest < ActionDispatch::IntegrationTest
  include ActionMailer::TestHelper

  # --- index ---
  test "index is public and lists active only" do
    get listings_url
    assert_response :success
    assert_match listings(:active_wand).title, response.body
    assert_match "by #{listings(:active_wand).created_by}", response.body
    assert_no_match listings(:draft_item).title, response.body
  end

  test "browse keeps sort when returning from a listing via back to browse" do
    browse = listings_url(sort: "views_desc")
    get browse
    assert_response :success
    assert_select "option[value=views_desc][selected]"

    get listing_url(listings(:active_wand)), headers: { "HTTP_REFERER" => browse }
    assert_response :success
    assert_select "a[href=?]", listings_path(sort: "views_desc"), text: "← Back to browse"
    assert_select "a[href=?]", listings_path, text: "Browse"

    get listings_url(sort: "views_desc")
    assert_response :success
    assert_select "option[value=views_desc][selected]"
  end

  test "browse sort resets after leaving browse" do
    get listings_url, params: { sort: "views_desc" }
    assert_select "option[value=views_desc][selected]"

    get root_url
    get listings_url
    assert_response :success
    assert_select "option[value=latest][selected]"
    assert_select "a[href=?]", listings_path, text: "Browse"
  end

  test "choosing latest replaces the remembered browse sort" do
    get listings_url, params: { sort: "views_desc" }
    get listings_url, params: { sort: "latest" }
    get listings_url
    assert_response :success
    assert_select "option[value=latest][selected]"
    get listing_url(listings(:active_wand)), headers: { "HTTP_REFERER" => listings_url(sort: "latest") }
    assert_select "a[href=?]", listings_path, text: "← Back to browse"
  end

  test "browse filters by category and remembers it" do
    listings(:active_wand).update_columns(category: "cards")
    listings(:cheap_silks).update_columns(category: "mentalism")
    listings(:expensive_deck).update_columns(category: "books")

    get listings_url
    assert_response :success
    assert_select "turbo-frame#browse_listings"
    assert_select "a[href=?]", listings_path(category: "cards"), text: "Cards"
    assert_no_match "Most expensive", response.body
    assert_no_match "Least expensive", response.body

    get listings_url, params: { category: "cards" }
    assert_response :success
    assert_match listings(:active_wand).title, response.body
    assert_no_match listings(:cheap_silks).title, response.body

    get listing_url(listings(:active_wand)), headers: { "HTTP_REFERER" => listings_url(category: "cards") }
    assert_select "a[href=?]", listings_path(category: "cards"), text: "← Back to browse"

    get listing_url(listings(:active_wand)), headers: { "HTTP_REFERER" => edit_listing_url(listings(:active_wand)) }
    assert_select "a[href=?]", listings_path, text: "← Back to browse"

    get listings_url
    assert_match listings(:active_wand).title, response.body
    assert_match listings(:cheap_silks).title, response.body
  end

  test "index includes most viewed sort option" do
    get listings_url
    assert_response :success
    assert_select "option[value=views_desc]", text: "Most viewed"
  end

  test "index sorts by most viewed" do
    listings(:cheap_silks).update_columns(views_count: 20)
    listings(:active_wand).update_columns(views_count: 8)
    listings(:expensive_deck).update_columns(views_count: 1)

    get listings_url, params: { sort: "views_desc" }
    assert_response :success
    assert_select "option[value=views_desc][selected]", text: "Most viewed"
    popular = response.body.index(listings(:cheap_silks).title)
    mid = response.body.index(listings(:active_wand).title)
    quiet = response.body.index(listings(:expensive_deck).title)
    assert popular < mid
    assert mid < quiet
  end

  test "index pins featured listing first when sorting by most viewed" do
    listings(:cheap_silks).update_columns(featured: true, views_count: 1)
    listings(:expensive_deck).update_columns(featured: false, views_count: 50)

    get listings_url, params: { sort: "views_desc" }
    assert_response :success
    featured_pos = response.body.index(listings(:cheap_silks).title)
    popular_pos = response.body.index(listings(:expensive_deck).title)
    assert featured_pos < popular_pos
  end

  test "index pins featured listings first regardless of sort" do
    featured = listings(:cheap_silks)
    featured.update_columns(featured: true)

    get listings_url, params: { sort: "latest" }
    assert_response :success
    featured_pos = response.body.index(featured.title)
    expensive_pos = response.body.index(listings(:expensive_deck).title)
    assert featured_pos < expensive_pos
    assert_match "Featured", response.body
  end

  test "show displays featured flag and admin toggle for admin" do
    listing = listings(:active_wand)
    listing.update_columns(featured: true)

    sign_in_as users(:admin)
    get listing_url(listing)
    assert_response :success
    assert_match "Featured", response.body
    assert_match "Remove featured flag", response.body
  end

  test "show does not display feature toggle to non-admins" do
    listing = listings(:active_wand)
    get listing_url(listing)
    assert_response :success
    assert_select "form[action=?]", feature_admin_listing_path(listing), count: 0
    assert_no_match "Remove featured flag", response.body
  end

  test "show displays rare flag and admin toggle for admin" do
    listing = listings(:active_wand)
    listing.update_columns(rare: true)

    sign_in_as users(:admin)
    get listing_url(listing)
    assert_response :success
    assert_match "Rare", response.body
    assert_match "Remove rare flag", response.body
  end

  test "show does not display rare toggle to non-admins" do
    listing = listings(:active_wand)
    get listing_url(listing)
    assert_response :success
    assert_select "form[action=?]", rare_admin_listing_path(listing), count: 0
    assert_no_match "Remove rare", response.body
  end

  test "browse paginates at 48 listings with numbered pages" do
    extra = Listing::BROWSE_PER_PAGE - Listing.active.count + 1
    extra.times do |i|
      listing = Listing.create!(
        user: users(:seller),
        title: "Paged extra #{i}",
        created_by: "Pager",
        condition: "good",
        price_cents: 1_000,
        currency: "USD",
        status: "draft"
      )
      listing.update_columns(status: "active", published_at: Time.current)
    end

    get listings_url
    assert_response :success
    assert_select "nav[aria-label=Pagination]"
    assert_select "a[href=?]", listings_path(page: 2), text: "2"
    assert_select "a[href=?]", listings_path(page: 2), text: "Next"
    assert_select "span[aria-current=page]", text: "1"
    assert_equal Listing::BROWSE_PER_PAGE, css_select(".listing-grid a").size

    get listings_url, params: { page: 2 }
    assert_response :success
    assert_select "span[aria-current=page]", text: "2"
    assert_select "a[href=?]", listings_path, text: "1"
    assert_select "a[href=?]", listings_path, text: "Previous"
    assert_equal 1, css_select(".listing-grid a").size
  end

  test "browse page is kept when returning from a listing" do
    extra = Listing::BROWSE_PER_PAGE - Listing.active.count + 1
    extra.times do |i|
      listing = Listing.create!(
        user: users(:seller),
        title: "Return page extra #{i}",
        created_by: "Pager",
        condition: "good",
        price_cents: 1_000,
        currency: "USD",
        status: "draft"
      )
      listing.update_columns(status: "active", published_at: Time.current)
    end
    listing = Listing.active.sorted_by("latest").offset(Listing::BROWSE_PER_PAGE).first

    get listing_url(listing), headers: { "HTTP_REFERER" => listings_url(page: 2) }
    assert_response :success
    assert_select "a[href=?]", listings_path(page: 2), text: "← Back to browse"
  end

  test "index shows rare flag on the card" do
    listings(:cheap_silks).update_columns(rare: true)

    get listings_url
    assert_response :success
    assert_match "Rare", response.body
  end

  # --- show ---
  test "show is public" do
    listing = listings(:active_wand)
    get listing_url(listing)
    assert_response :success
    assert_match listing.display_title, response.body
    assert_match "Used ebony wand by Dai Vernon", response.body
    assert_match %r{/listings/#{listing.slug}\z}, listing_url(listing)
  end

  test "show includes unique SEO meta and product structured data" do
    listing = listings(:active_wand)
    get listing_url(listing)
    assert_response :success
    assert_select "title", text: listing.seo_title
    assert_select "meta[name=description][content=?]", listing.seo_description
    assert_select "link[rel=canonical][href=?]", listing_url(listing)
    assert_select "meta[property='og:title'][content=?]", listing.seo_title
    assert_select "meta[property='og:type'][content=?]", "product"
    assert_select "meta[name='twitter:card'][content=?]", "summary_large_image"
    assert_select "script[type='application/ld+json']", /"@type":"Product"/
    assert_select "script[type='application/ld+json']", /#{Regexp.escape(listing.title)}/
    assert_select "meta[name=robots][content=?]", "index, follow"
  end

  test "non-public listings are noindexed" do
    sign_in_as users(:seller)
    get listing_url(listings(:draft_item))
    assert_response :success
    assert_select "meta[name=robots][content=?]", "noindex, nofollow"
    assert_select "script[type='application/ld+json']", count: 0
  end

  test "numeric listing url redirects to the slug" do
    listing = listings(:active_wand)
    get "/listings/#{listing.id}"
    assert_redirected_to listing_path(listing)
    assert_equal 301, response.status
    follow_redirect!
    assert_response :success
    assert_match listing.title, response.body
  end

  test "numeric edit url redirects to the slug" do
    listing = listings(:active_wand)
    sign_in_as users(:seller)
    get "/listings/#{listing.id}/edit"
    assert_redirected_to edit_listing_path(listing)
    assert_equal 301, response.status
    follow_redirect!
    assert_response :success
  end

  test "guest view increments the listing view count" do
    listing = listings(:active_wand)
    assert_difference -> { listing.reload.views_count }, 1 do
      get listing_url(listing)
    end
    assert_response :success
    assert_match "1 view", response.body
  end

  test "repeat guest view does not increment again" do
    listing = listings(:active_wand)
    get listing_url(listing)
    assert_no_difference -> { listing.reload.views_count } do
      get listing_url(listing)
    end
  end

  test "owner view does not increment the listing view count" do
    sign_in_as users(:seller)
    listing = listings(:active_wand)
    assert_no_difference -> { listing.reload.views_count } do
      get listing_url(listing)
    end
    assert_match "0 views", response.body
  end

  test "signed-in buyer view increments the listing view count" do
    sign_in_as users(:buyer)
    listing = listings(:active_wand)
    assert_difference -> { listing.reload.views_count }, 1 do
      get listing_url(listing)
    end
    assert_response :success
    assert_match "1 view", response.body
  end

  test "repeat signed-in buyer view does not increment again" do
    sign_in_as users(:buyer)
    listing = listings(:active_wand)
    get listing_url(listing)
    assert_no_difference -> { listing.reload.views_count } do
      get listing_url(listing)
    end
  end

  test "distinct guests increment the view count separately" do
    listing = listings(:active_wand)

    first = open_session
    first.get listing_url(listing), env: { "REMOTE_ADDR" => "203.0.113.10" }
    first.assert_response :success

    second = open_session
    second.get listing_url(listing), env: { "REMOTE_ADDR" => "203.0.113.20" }
    second.assert_response :success

    assert_equal 2, listing.reload.views_count
    assert_equal 2, listing.listing_views.count
  end

  test "owner preview does not increment the listing view count" do
    sign_in_as users(:seller)
    listing = listings(:active_wand)
    assert_no_difference -> { listing.reload.views_count } do
      get listing_url(listing, preview: 1)
    end
  end

  test "viewing a sold listing does not increment the view count" do
    sign_in_as users(:admin)
    listing = listings(:sold_item)
    assert_no_difference -> { listing.reload.views_count } do
      get listing_url(listing)
    end
  end

  test "show displays the stored view count" do
    listing = listings(:active_wand)
    listing.update_columns(views_count: 12)
    sign_in_as users(:seller)

    get listing_url(listing)
    assert_response :success
    assert_select ".listing-show-meta .listing-views", text: "12 views"
    assert_select ".listing-show-meta .listing-show-condition", text: listing.condition_label
    listing.update_columns(category: "cards")
    get listing_url(listing)
    assert_select ".listing-show-meta a.listing-show-category", text: "Cards"
    assert_select ".listing-show-meta .listing-show-condition", text: listing.condition_label
  end

  test "listing shows public display name when set" do
    users(:seller).update!(public_name: "Wand Wizard")
    get listing_url(listings(:active_wand))
    assert_response :success
    assert_match "Wand Wizard", response.body
    assert_no_match "Demo Seller", response.body
  end

  test "guest sees create account CTA instead of buy button" do
    listing = listings(:active_wand)
    get listing_url(listing)
    assert_response :success
    assert_match "Create an Account to purchase", response.body
    assert_no_match "Buy with PayPal", response.body
    assert_match(/Message seller/, response.body)
    assert_match(/disabled/, response.body)
    return_to = listing_path(listing)
    assert_select "a[href=?]", new_registration_path(return_to: return_to), text: "Create an Account to purchase"
    assert_select "a[href=?]", new_session_path(return_to: return_to), text: "Sign in"
    assert_select "header a[href=?]", new_session_path(return_to: return_to), text: "Sign in"
    assert_select "header a[href=?]", new_registration_path(return_to: return_to), text: "Sign up"
  end

  test "signed-in buyer sees paypal buy, ship-to fields, and active message seller" do
    sign_in_as users(:buyer)
    get listing_url(listings(:active_wand))
    assert_response :success
    assert_match "Buy with PayPal", response.body
    assert_no_match "Create an Account to purchase", response.body
    assert_match new_listing_conversation_path(listings(:active_wand)), response.body
    assert_select "input[name=ship_to_line1][required]"
    assert_select "select[name=ship_to_state]"
    assert_select "[data-checkout-address-target=panel].hidden"
    assert_select "input[name=save_address][checked]"
    assert_no_match "Don’t save this as my default address", response.body
    assert_match "Save as my default address", response.body
  end

  test "guest outside the United States cannot buy or sign up from a listing" do
    %w[GB CA AU].each do |country|
      get listing_url(listings(:active_wand)), headers: geo_headers(country)
      assert_response :success
      assert_match "Not available in your region", response.body, "expected #{country} guest to be blocked"
      assert_no_match "Buy with PayPal", response.body
      assert_no_match "Create an Account to purchase", response.body
    end
  end

  test "buyer outside the United States cannot see checkout" do
    sign_in_as users(:buyer)

    %w[GB CA AU].each do |country|
      get listing_url(listings(:active_wand)), headers: geo_headers(country)
      assert_response :success
      assert_match "Buying is only available", response.body, "expected #{country} buyer to hide checkout"
      assert_no_match "Buy with PayPal", response.body
    end
  end

  test "new listing is blocked outside the United States" do
    sign_in_as users(:seller)
    get new_listing_url, headers: geo_headers("GB")
    assert_response :forbidden
    assert_match "Selling is only available", response.body
  end

  test "admin can open new listing from outside the region" do
    sign_in_as users(:admin)
    get new_listing_url, headers: geo_headers("GB")
    assert_response :success
    assert_match "New listing", response.body
  end

  test "owner can preview listing as a buyer" do
    sign_in_as users(:seller)
    listing = listings(:active_wand)

    get listing_url(listing)
    assert_response :success
    assert_match "View as buyer", response.body
    assert_match "Edit listing", response.body
    assert_no_match "Buy with PayPal", response.body

    get listing_url(listing, preview: 1)
    assert_response :success
    assert_match "Previewing how buyers see this listing", response.body
    assert_match "Buy with PayPal", response.body
    assert_no_match "Edit listing", response.body
  end

  test "listing opened from my listings links back there" do
    sign_in_as users(:seller)
    get listing_url(listings(:active_wand), from: "mine")
    assert_response :success
    assert_match "Back to my listings", response.body
    assert_no_match "Back to browse", response.body
  end

  test "listing opened from a profile links back to that profile" do
    seller = users(:seller)
    get listing_url(listings(:active_wand)), headers: { "HTTP_REFERER" => user_url(seller) }
    assert_response :success
    assert_select "a[href=?]", user_path(seller), text: "← Back to profile"
    assert_no_match "Back to browse", response.body
  end

  test "listing with from username links back to that profile" do
    seller = users(:seller)
    get listing_url(listings(:active_wand), from: seller.username)
    assert_response :success
    assert_select "a[href=?]", user_path(seller), text: "← Back to profile"
    assert_no_match "Back to browse", response.body
  end

  test "listing opened from an admin user page links back there" do
    seller = users(:seller)
    listing = listings(:active_wand)
    sign_in_as users(:admin)
    get listing_url(listing, from: "admin")
    assert_response :success
    assert_select "a[href=?]", admin_user_path(seller), text: "← Back to user"
    assert_no_match "Back to browse", response.body
    assert_no_match "Back to profile", response.body
  end

  test "listing opened from an admin user referer links back there" do
    seller = users(:seller)
    sign_in_as users(:admin)
    get listing_url(listings(:active_wand)), headers: { "HTTP_REFERER" => admin_user_url(seller) }
    assert_response :success
    assert_select "a[href=?]", admin_user_path(seller), text: "← Back to user"
    assert_no_match "Back to browse", response.body
  end

  # --- new ---
  test "new requires authentication" do
    get new_listing_url
    assert_redirected_to new_session_url
  end

  test "new listing form has a single flat shipping fee" do
    sign_in_as users(:seller)
    get new_listing_url
    assert_response :success
    assert_select "input[name='listing[shipping_dollars]']"
    assert_select "input[name='listing[shipping_us_dollars]']", count: 0
    assert_select "input[name='listing[shipping_ca_dollars]']", count: 0
    assert_match "Flat shipping fee", response.body
    assert_select "input[name='listing[free_shipping]'][type=checkbox]:not([checked])"
    assert_match "Free shipping", response.body
  end

  test "buyer sees the flat shipping fee without a total" do
    listings(:active_wand).update!(shipping_dollars: "8.00")
    sign_in_as users(:buyer)
    get listing_url(listings(:active_wand)), headers: geo_headers("US")
    assert_response :success
    assert_match "+ $8.00 shipping", response.body
    assert_no_match "Total", response.body
    assert_select "input[name=ship_to][value=CA]", count: 0
    assert_match "Buy with PayPal — $48.00", response.body
  end

  test "buyer sees free shipping on the listing" do
    listings(:active_wand).update!(free_shipping: true, shipping_dollars: "8.00")
    sign_in_as users(:buyer)
    get listing_url(listings(:active_wand)), headers: geo_headers("US")
    assert_response :success
    assert_match "Free shipping", response.body
    assert_no_match "+ $8.00 shipping", response.body
    assert_match "Buy with PayPal — $40.00", response.body
  end

  test "new is available when signed in without creating a record" do
    sign_in_as users(:seller)
    assert_no_difference "Listing.count" do
      get new_listing_url
    end
    assert_response :success
    assert_match "Choose photos", response.body
    assert_match "pending-photos", response.body
    assert_match "Drag photos here", response.body
    assert_select "[data-pending-photos-target=dropzone]"
    assert_select "form.listing-show.listing-form"
    assert_select "form.listing-theme.listing-show"
    assert_select ".listing-show-detail"
    assert_select ".listing-form-title", count: 2
    assert_select "label", text: /Created by/
    assert_match "You can’t list your own creations", response.body
    assert_select "input[name='listing[created_by]'][required]"
    assert_select "select[name='listing[condition]'] option[value='']", text: /Select condition/
    assert_select "select[name='listing[condition]'] option[value=good][selected]", count: 0
    assert_select "select[name='listing[condition]'] option[value=like_new][selected]", count: 0
    assert_select "select[name='listing[includes_instructions]'] option[value=true][selected]", text: "Comes with instructions"
    assert_select "select[name='listing[includes_instructions]'] option[value=false]", text: "No instructions included"
    assert_select "input[name='listing[offers_enabled]'][type=checkbox]:not([checked])"
    assert_select "input[name='listing[price_dollars]'][inputmode=decimal][data-controller='money-field']"
    assert_select "input[name='listing[retail_price_dollars]']", count: 0
    assert_no_match "Retail price", response.body
    assert_select "input[name='listing[demo_video_url]']"
    assert_match "Demo video", response.body
  end

  test "new form greys publish when seller has no paypal email" do
    buyer = users(:buyer)
    assert_not buyer.can_sell?
    sign_in_as buyer

    get new_listing_url
    assert_response :success
    assert_match "Publish listing", response.body
    assert_match "aria-disabled=\"true\"", response.body
    assert_match "PayPal email in Profile", response.body
    # Disabled button, not a submit control for publish
    assert_select "button[type=button][disabled]", text: /Publish listing/
  end

  test "new form enables publish when seller can sell" do
    sign_in_as users(:seller)
    assert users(:seller).can_sell?

    get new_listing_url
    assert_response :success
    assert_select "button[type=submit][name='listing[publish]'][value='1']", text: /Publish listing/
    assert_no_match "before publishing", response.body
  end

  test "draft publish enables after paypal is added without re-editing fields" do
    buyer = users(:buyer)
    sign_in_as buyer

    draft = buyer.listings.create!(
      title: "Ready to publish",
      description: "Has content",
      condition: "good",
      currency: "USD",
      status: "draft",
      price_cents: 2_500
    )
    draft.photos.attach(io: File.open(sample_photo_path, "rb"), filename: "sample.jpg", content_type: "image/jpeg")

    get edit_listing_url(draft)
    assert_select "button[type=button][disabled]", text: /Publish listing/
    assert_match "PayPal email in Profile", response.body

    # User adds PayPal via profile (real request path, not a direct model update)
    patch profile_url, params: {
      user: { paypal_email: "now-selling@example.com" }
    }
    assert_redirected_to profile_url
    assert_equal "now-selling@example.com", buyer.reload.paypal_email
    assert buyer.can_sell?

    get edit_listing_url(draft)
    assert_response :success
    # Draft + PayPal: Publish is a real submit control (not greyed for dirtiness)
    assert_select "button[type=submit][name='listing[publish]'][value='1']:not([disabled])", text: /Publish listing/
    assert_no_match "before publishing", response.body
    assert_no_match "PayPal email in Profile", response.body
  end

  test "draft can be published after paypal is added via profile" do
    buyer = users(:buyer)
    sign_in_as buyer

    draft = buyer.listings.create!(
      title: "Publish after paypal",
      description: "Full details",
      condition: "good",
      currency: "USD",
      status: "draft",
      price_cents: 3_000
    )
    draft.photos.attach(io: File.open(sample_photo_path, "rb"), filename: "sample.jpg", content_type: "image/jpeg")

    # Cannot publish yet
    patch listing_url(draft), params: {
      listing: {
        title: draft.title,
        created_by: "Test Creator",
        description: draft.description,
        condition: draft.condition,
        price_dollars: "30.00",
        publish: "1",
        tos_accepted: "1"
      }
    }
    assert_response :unprocessable_entity
    assert_equal "draft", draft.reload.status
    assert_match(/PayPal email/i, response.body)

    # Add PayPal on profile
    patch profile_url, params: {
      user: { paypal_email: "seller-ready@example.com" }
    }
    assert_redirected_to profile_url

    # Publish succeeds without changing listing fields
    patch listing_url(draft), params: {
      listing: {
        title: draft.title,
        created_by: "Test Creator",
        description: draft.description,
        condition: draft.condition,
        price_dollars: "30.00",
        publish: "1",
        tos_accepted: "1"
      }
    }
    assert_redirected_to listing_url(draft)
    assert_equal "pending", draft.reload.status
    assert_match(/approval/i, flash[:notice].to_s)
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
    assert listing.includes_instructions?
    assert_not listing.photos.attached?
    assert_redirected_to listing_url(listing)
  end

  test "create can mark a listing as having no instructions" do
    sign_in_as users(:seller)
    post listings_url, params: {
      listing: {
        title: "No booklet",
        condition: "good",
        price_dollars: "20.00",
        includes_instructions: "false",
        publish: "0"
      }
    }
    listing = Listing.order(:id).last
    assert_equal "No booklet", listing.title
    assert_not listing.includes_instructions?
    assert_equal "No instructions included", listing.instructions_label
    get listing_url(listing)
    assert_match "No instructions included", response.body
  end

  test "create with free shipping zeros a posted fee" do
    sign_in_as users(:seller)
    post listings_url, params: {
      listing: {
        title: "Shipped free",
        created_by: "Vernon",
        condition: "good",
        price_dollars: "30.00",
        shipping_dollars: "8.00",
        free_shipping: "1",
        publish: "0"
      }
    }
    listing = Listing.order(:id).last
    assert listing.free_shipping?
    assert_equal 0, listing.shipping_cents
    assert_not listing.charged_shipping?
    get listing_url(listing)
    assert_match "Free shipping", response.body
  end

  test "create ignores a posted retail price" do
    sign_in_as users(:seller)
    post listings_url, params: {
      listing: {
        title: "Used cups",
        condition: "good",
        price_dollars: "40.00",
        retail_price_dollars: "75.00",
        publish: "0"
      }
    }
    listing = Listing.order(:id).last
    assert_nil listing.retail_price_cents
    get listing_url(listing)
    assert_no_match "75.00 retail", response.body
    assert_no_match "Save $35.00!", response.body
  end

  test "create published submits for admin approval" do
    admin = users(:admin)
    admin.update!(email_address: AppConfig.admin_notify_email)
    seller = users(:other_seller)
    sign_in_as seller

    assert_difference -> { admin.notifications.where(kind: "listing_pending").count }, 1 do
      assert_emails 1 do
        post listings_url, params: {
          listing: {
            title: "Brand new effect for sale",
            created_by: "Test Creator",
            description: "Great condition",
            condition: "like_new",
            price_dollars: "42.00",
            publish: "1",
            tos_accepted: "1",
            photos: [ sample_photo_upload ]
          }
        }
      end
    end

    listing = Listing.order(:id).last
    assert_equal "pending", listing.status
    assert_equal seller, listing.user
    assert listing.photos.attached?
    assert_redirected_to listing_url(listing)
    assert_match(/approval/i, flash[:notice].to_s)

    note = admin.notifications.where(kind: "listing_pending").order(:id).last
    assert_match "Brand new effect for sale", note.title
    assert_equal listing_path(listing), note.url
  end

  test "admin publish goes live without approval" do
    admin = users(:admin)
    sign_in_as admin

    assert_no_difference -> { Notification.where(kind: "listing_pending").count } do
      assert_no_enqueued_emails do
        post listings_url, params: {
          listing: {
            title: "Admin listed this themselves",
            created_by: "Test Creator",
            description: "No review needed",
            condition: "good",
            price_dollars: "25.00",
            publish: "1",
            tos_accepted: "1",
            photos: [ sample_photo_upload ]
          }
        }
      end
    end

    listing = Listing.order(:id).last
    assert_equal "active", listing.status
    assert_equal admin, listing.user
    assert_redirected_to listing_url(listing)
    assert_match(/published/i, flash[:notice].to_s)
    assert_no_match(/approval/i, flash[:notice].to_s)
  end

  test "create publish without photo fails" do
    sign_in_as users(:seller)
    assert_no_difference "Listing.count" do
      post listings_url, params: {
        listing: {
          title: "No photo publish",
          created_by: "Test Creator",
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
          created_by: "Test Creator",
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

  test "edit form shows update listing for published listing" do
    sign_in_as users(:seller)
    get edit_listing_url(listings(:active_wand))
    assert_response :success
    assert_match "Update listing", response.body
    assert_no_match "Publish listing", response.body
    assert_no_match "Save draft", response.body
    assert_select "form[data-form-dirty-gate-value='true']"
    assert_select "button[type=submit][name='listing[publish]'][value='1'][disabled]", text: /Update listing/
  end

  test "edit form greys update and resubmit until a pending listing changes" do
    listing = listings(:draft_item)
    listing.update!(status: "pending")
    sign_in_as users(:seller)

    get edit_listing_url(listing)
    assert_response :success
    assert_no_match "Save draft", response.body
    assert_select "form[data-form-dirty-gate-value='true']"
    assert_select "button[type=submit][name='listing[publish]'][value='1'][disabled]", text: "Update & resubmit"
  end

  test "admin edit of a pending listing says update and approve" do
    listing = listings(:draft_item)
    listing.update!(status: "pending")
    sign_in_as users(:admin)

    get edit_listing_url(listing)
    assert_response :success
    assert_select "button[type=submit][name='listing[publish]'][value='1']", text: "Update and approve"
    assert_no_match "Update & resubmit", response.body
  end

  test "edit form shows publish listing for draft" do
    sign_in_as users(:seller)
    get edit_listing_url(listings(:draft_item))
    assert_response :success
    assert_match "Publish listing", response.body
    assert_match "Save draft", response.body
    assert_no_match "Update listing", response.body
  end

  test "admin can open edit" do
    sign_in_as users(:admin)
    listing = listings(:active_wand)
    get edit_listing_url(listing)
    assert_response :success
    assert_select "h2", "Admin"
    assert_select "form[action=?]", feature_admin_listing_path(listing)
    assert_select "form[action=?]", return_to_draft_admin_listing_path(listing)
  end

  test "seller edit does not show admin section" do
    sign_in_as users(:seller)
    get edit_listing_url(listings(:active_wand))
    assert_response :success
    assert_select "h2", text: "Admin", count: 0
    assert_select "form[action=?]", feature_admin_listing_path(listings(:active_wand)), count: 0
  end

  test "seller cannot edit a sold listing" do
    sign_in_as users(:seller)
    listing = listings(:sold_item)
    get edit_listing_url(listing)
    assert_redirected_to listing_url(listing)
    assert_match(/can’t be edited/i, flash[:alert].to_s)

    patch listing_url(listing), params: { listing: { title: "Nope", publish: "1" } }
    assert_redirected_to listing_url(listing)
    assert_equal "Already sold hat", listing.reload.title
  end

  test "admin can open edit on a sold listing" do
    sign_in_as users(:admin)
    listing = listings(:sold_item)
    get edit_listing_url(listing)
    assert_response :success
    assert_select "h2", "Admin"
    assert_select "form[action=?]", feature_admin_listing_path(listing), count: 0
    assert_select "button[disabled]", text: /Add featured flag/
    assert_select "form[action=?]", return_to_draft_admin_listing_path(listing), count: 0
    assert_select "form[data-form-dirty-gate-value='true']"
    assert_select "button[type=submit][name='listing[publish]'][value='1'][disabled]", text: /Update listing/
    assert_no_match "Save draft", response.body
    assert_no_match "Publish listing", response.body
  end

  test "admin can update a sold listing without unselling it" do
    sign_in_as users(:admin)
    listing = listings(:sold_item)
    patch listing_url(listing), params: {
      listing: {
        title: "Updated sold title",
        created_by: listing.created_by,
        condition: "good",
        price_dollars: "10.00",
        publish: "1"
      }
    }
    assert_redirected_to listing_url(listing)
    listing.reload
    assert_equal "Updated sold title", listing.title
    assert listing.sold?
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

  test "update redirects to the listing even when return_to is my listings" do
    sign_in_as users(:seller)
    listing = listings(:active_wand)
    patch listing_url(listing), params: {
      return_to: my_listings_path,
      listing: {
        title: "Stay on listing after edit",
        description: listing.description,
        condition: listing.condition,
        price_dollars: format("%.2f", listing.price_dollars),
        publish: "1"
      }
    }
    assert_redirected_to listing_url(listing)
  end

  test "owner can add a demo video and buyers see only the titled link" do
    sign_in_as users(:seller)
    listing = listings(:active_wand)
    patch listing_url(listing), params: {
      listing: {
        title: listing.title,
        description: listing.description,
        condition: listing.condition,
        demo_video_url: "https://www.youtube.com/watch?v=dQw4w9wgGcQ",
        price_dollars: listing.price_dollars,
        publish: "1"
      }
    }
    assert_redirected_to listing_url(listing)
    listing.reload
    assert_equal "https://www.youtube.com/watch?v=dQw4w9wgGcQ", listing.demo_video_url
    assert_equal "YouTube video", listing.demo_video_title

    sign_in_as users(:buyer)
    get listing_url(listing)
    assert_response :success
    assert_select "h2", text: "Demo video"
    assert_select "a[href=?][target=_blank]", listing.demo_video_url, text: "YouTube video"
    assert_no_match "iframe", response.body
    assert_no_match "youtube.com/embed", response.body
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

  test "edit form hides tos when seller already accepted" do
    sign_in_as users(:seller)
    get edit_listing_url(listings(:active_wand))
    assert_response :success
    assert_select "input[name='listing[tos_accepted]']", count: 0
  end

  test "title change does not require tos after the first accept" do
    sign_in_as users(:seller)
    listing = listings(:active_wand)
    patch listing_url(listing), params: {
      listing: {
        title: "Changed title after tos",
        description: listing.description,
        condition: listing.condition,
        price_dollars: format("%.2f", listing.price_dollars),
        publish: "1",
        tos_accepted: "0"
      }
    }
    assert_redirected_to listing_url(listing)
    assert_equal "Changed title after tos", listing.reload.title
  end

  test "title change requires tos if seller has not accepted yet" do
    users(:seller).update_column(:tos_accepted_at, nil)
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

  test "draft to pending notifies admin for approval" do
    admin = users(:admin)
    admin.update!(email_address: AppConfig.admin_notify_email)
    sign_in_as users(:seller)
    listing = listings(:draft_item)

    assert_difference -> { admin.notifications.where(kind: "listing_pending").count }, 1 do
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
    assert_equal "pending", listing.reload.status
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
    assert_redirected_to my_listings_url
    assert_equal "removed", listing.reload.status
    assert Listing.exists?(listing.id)
  end

  test "cannot remove sold listing" do
    sign_in_as users(:seller)
    listing = listings(:sold_item)
    delete listing_url(listing)
    assert_redirected_to listing_url(listing)
    assert_equal "sold", listing.reload.status
  end

  test "sold listing show is public and has no buy actions" do
    listing = listings(:sold_item)
    get listing_url(listing)
    assert_response :success
    assert_match listing.title, response.body
    assert_match "Sold", response.body
    assert_no_match "Buy with PayPal", response.body
    assert_no_match "Create an Account to purchase", response.body
    assert_select "button[disabled]", text: /Share/
    assert_select "button[disabled]", text: /Wishlist/
    assert_select "button[disabled]", text: /Message seller/
    assert_select "a[href=?]", new_session_path(return_to: listing_path(listing)), text: "Follow"
    assert_select "button[disabled]", text: /Follow/, count: 0
    assert_select "a[href=?]", listing_orders_path(listing), count: 0
    assert_select "a[href=?]", new_listing_conversation_path(listing), count: 0
  end

  test "sold listing show disables buyer actions when signed in" do
    sign_in_as users(:buyer)
    listing = listings(:sold_item)
    get listing_url(listing)
    assert_response :success
    assert_no_match "Buy with PayPal", response.body
    assert_select "form[action=?]", listing_wishlist_items_path(listing), count: 0
    assert_select "form[action=?]", listing_orders_path(listing), count: 0
    assert_select "a[href=?]", new_listing_conversation_path(listing), count: 0
    assert_select "button[disabled]", text: /Message seller/
    assert_select "form[action=?]", follow_path(follows(:buyer_follows_seller))
    assert_select "button[disabled]", text: /Follow/, count: 0
    assert_select "button[disabled]", text: /Unfollow/, count: 0
  end

  test "seller can view sold listing without edit actions" do
    sign_in_as users(:seller)
    listing = listings(:sold_item)
    get listing_url(listing)
    assert_response :success
    assert_no_match "Edit listing", response.body
    assert_no_match "View as buyer", response.body
  end

  test "admin can view sold listing with edit and featured disabled" do
    sign_in_as users(:admin)
    get listing_url(listings(:sold_item))
    assert_response :success
    assert_select "form[action=?]", feature_admin_listing_path(listings(:sold_item)), count: 0
    assert_select "button[disabled]", text: /Add featured flag/
    assert_select "a[href=?]", edit_listing_path(listings(:sold_item)), text: "Edit listing"
  end

  test "admin sees edit listing on another seller's live listing" do
    sign_in_as users(:admin)
    listing = listings(:active_wand)
    get listing_url(listing)
    assert_response :success
    assert_select "a[href=?]", edit_listing_path(listing), text: "Edit listing"
    assert_select "h2", "Admin"
    assert_select "form[action=?]", return_to_draft_admin_listing_path(listing)
    assert_select "textarea[name=reason]"
    assert_match "Buy with PayPal", response.body
    assert_select "form[action=?]", listing_orders_path(listing)
  end

  test "admin send to draft form is hidden on sold listings" do
    sign_in_as users(:admin)
    get listing_url(listings(:sold_item))
    assert_response :success
    assert_select "form[action=?]", return_to_draft_admin_listing_path(listings(:sold_item)), count: 0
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
