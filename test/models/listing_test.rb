require "test_helper"

class ListingTest < ActiveSupport::TestCase
  include ActionMailer::TestHelper
  test "assigns a unique slug from the title on create" do
    listing = Listing.create!(
      user: users(:seller),
      title: "Used ebony wand copy",
      condition: "good",
      price_cents: 2_000,
      currency: "USD",
      status: "draft"
    )
    assert_equal "used-ebony-wand-copy", listing.slug
    assert_equal "used-ebony-wand-copy", listing.to_param
  end

  test "suffixes colliding slugs" do
    listing = Listing.create!(
      user: users(:seller),
      title: "Used ebony wand",
      condition: "good",
      price_cents: 2_000,
      currency: "USD",
      status: "draft"
    )
    assert_equal "used-ebony-wand-2", listing.slug
  end

  test "reserved titles become listing" do
    listing = Listing.create!(
      user: users(:seller),
      title: "New",
      condition: "good",
      price_cents: 2_000,
      currency: "USD",
      status: "draft"
    )
    assert_equal "listing", listing.slug
  end

  test "numeric titles are not used as slugs" do
    listing = Listing.create!(
      user: users(:seller),
      title: "9",
      condition: "good",
      price_cents: 2_000,
      currency: "USD",
      status: "draft"
    )
    assert_equal "listing", listing.slug
    assert_not_equal listing.id.to_s, listing.slug
  end

  test "slug stays stable after the title changes" do
    listing = listings(:active_wand)
    original = listing.slug
    listing.update!(title: "Brand new wand name")
    assert_equal original, listing.reload.slug
    assert_equal original, listing.to_param
  end

  test "display_title includes the creator" do
    listing = listings(:active_wand)
    assert_equal "Used ebony wand by Dai Vernon", listing.display_title

    listing.created_by = nil
    assert_equal "Used ebony wand", listing.display_title
  end

  test "publish requires created_by" do
    listing = listings(:draft_item)
    listing.created_by = nil
    listing.status = "active"
    assert_not listing.valid?
    assert_includes listing.errors[:created_by], "can't be blank"
  end

  test "from_param! finds by slug or numeric id" do
    listing = listings(:active_wand)
    assert_equal listing, Listing.from_param!(listing.slug)
    assert_equal listing, Listing.from_param!(listing.id.to_s)
  end

  test "demo video url is optional and stores a title" do
    listing = listings(:active_wand)
    listing.update!(demo_video_url: "youtu.be/dQw4w9wgGcQ?si=referralcode")
    assert_equal "https://youtu.be/dQw4w9wgGcQ", listing.reload.demo_video_url
    assert_equal "YouTube video", listing.demo_video_title
    assert_equal "https://youtu.be/dQw4w9wgGcQ", listing.demo_video_href
    assert_equal "YouTube video", listing.demo_video_display_title
  end

  test "demo video url rejects javascript links" do
    listing = listings(:active_wand)
    listing.demo_video_url = "javascript:alert(1)"
    assert_not listing.valid?
    assert listing.errors[:demo_video_url].any?
  end

  test "clearing demo video url clears the title" do
    listing = listings(:active_wand)
    listing.update_columns(demo_video_url: "https://youtu.be/abc", demo_video_title: "Old title")
    listing.update!(demo_video_url: "")
    assert_nil listing.reload.demo_video_url
    assert_nil listing.demo_video_title
  end

  test "condition dropdown includes short hints" do
    labels = Listing.condition_options.map(&:first)
    assert_includes labels, "Like new — barely used"
    assert_includes labels, "Good — used, still solid"
    assert_includes labels, "Poor — obvious wear"
  end

  test "recently_sold returns paid sold listings newest first" do
    older = listings(:sold_item)
    newer = listings(:cheap_silks)
    newer.update!(status: "sold")
    Order.create!(
      listing: newer,
      buyer: users(:buyer),
      seller: newer.user,
      amount_cents: newer.price_cents,
      currency: "USD",
      status: "paid",
      paid_at: 1.hour.ago,
      tos_accepted_at: 1.hour.ago,
      **valid_ship_to
    )

    sold = Listing.recently_sold(limit: 8)
    assert_equal [ newer, older ], sold
    assert_not_includes sold, listings(:active_wand)
  end

  test "record_view! counts a unique visitor once" do
    listing = listings(:active_wand)
    assert_equal 0, listing.views_count

    assert listing.record_view!(viewer: users(:buyer), visitor_key: "u:#{users(:buyer).id}")
    assert_equal 1, listing.reload.views_count
    assert_equal 1, listing.listing_views.count
    assert_not listing.record_view!(viewer: users(:buyer), visitor_key: "u:#{users(:buyer).id}")
    assert_equal 1, listing.reload.views_count
    assert_equal 1, listing.listing_views.count
  end

  test "record_view! counts distinct visitors separately" do
    listing = listings(:active_wand)

    assert listing.record_view!(viewer: users(:buyer), visitor_key: "u:#{users(:buyer).id}")
    assert listing.record_view!(viewer: nil, visitor_key: "guest-a")
    assert listing.record_view!(viewer: users(:admin), visitor_key: "u:#{users(:admin).id}")

    assert_equal 3, listing.reload.views_count
    assert_equal 3, listing.listing_views.count
  end

  test "record_view! lets the same visitor count on different listings" do
    key = "u:#{users(:buyer).id}"

    assert listings(:active_wand).record_view!(viewer: users(:buyer), visitor_key: key)
    assert listings(:cheap_silks).record_view!(viewer: users(:buyer), visitor_key: key)

    assert_equal 1, listings(:active_wand).reload.views_count
    assert_equal 1, listings(:cheap_silks).reload.views_count
  end

  test "record_view! ignores the owner" do
    listing = listings(:active_wand)
    assert_not listing.record_view!(viewer: listing.user, visitor_key: "u:#{listing.user_id}")
    assert_equal 0, listing.reload.views_count
    assert_equal 0, listing.listing_views.count
  end

  test "record_view! ignores blank visitor keys and hidden listings" do
    listing = listings(:active_wand)

    assert_not listing.record_view!(viewer: users(:buyer), visitor_key: "")
    assert_not listing.record_view!(viewer: users(:buyer), visitor_key: nil)
    assert_equal 0, listing.reload.views_count

    listings(:draft_item).update_columns(views_count: 0)
    assert_not listings(:draft_item).record_view!(viewer: users(:buyer), visitor_key: "guest-a")
    assert_not listings(:sold_item).record_view!(viewer: users(:buyer), visitor_key: "guest-a")
    assert_equal 0, listings(:draft_item).reload.views_count
    assert_equal 0, listings(:sold_item).reload.views_count
  end

  test "instructions default to included" do
    listing = Listing.new(user: users(:seller), title: "Cue", condition: "good", status: "draft")
    assert listing.includes_instructions?
    assert_equal "Comes with instructions", listing.instructions_label
  end

  test "instructions options are the two buyer-facing labels" do
    assert_equal [
      [ "Comes with instructions", true ],
      [ "No instructions included", false ]
    ], Listing.instructions_options
  end

  test "conditions only allow like_new good poor" do
    listing = listings(:active_wand)
    listing.condition = "fair"
    assert_not listing.valid?
    assert_includes listing.errors[:condition], "is not included in the list"

    listing.condition = "like_new"
    assert listing.valid?
  end

  test "price bounds" do
    listing = listings(:active_wand)
    listing.price_cents = 99
    assert_not listing.valid?

    listing.price_cents = 100
    assert listing.valid?

    listing.price_cents = 600_000
    assert_not listing.valid?

    listing.price_cents = 2_500
    assert listing.valid?
  end

  test "retail price is optional and must beat the asking price" do
    listing = listings(:active_wand)
    listing.retail_price_cents = nil
    assert listing.valid?

    listing.retail_price_dollars = ""
    assert_nil listing.retail_price_cents
    assert listing.valid?

    listing.retail_price_cents = listing.price_cents
    assert_not listing.valid?
    assert_includes listing.errors[:retail_price_dollars], "must be higher than the asking price"

    listing.retail_price_cents = listing.price_cents + 500
    assert listing.valid?
    assert_equal 5.0, listing.savings_dollars
  end

  test "seo_title and seo_description are unique per listing" do
    wand = listings(:active_wand)
    silks = listings(:cheap_silks)

    assert_equal "Used ebony wand by Dai Vernon — MagicShire", wand.seo_title
    assert_equal "Jewel-tone silks by Duane Henry — MagicShire", silks.seo_title
    assert_not_equal wand.seo_description, silks.seo_description
    assert_includes wand.seo_description, "Light stage wear"
    assert_includes wand.seo_description, "$40.00"
    assert_includes wand.seo_description, "Good"
    assert wand.seo_description.length <= 160
  end

  test "seo_description falls back when the listing has no description" do
    listing = listings(:active_wand)
    listing.description = ""
    text = listing.seo_description
    assert_includes text, listing.title
    assert_includes text, "used magic"
    assert_includes text, "$40.00"
  end

  test "sorted_by latest" do
    latest = Listing.active.sorted_by("latest")
    assert_equal Listing.active.newest.pluck(:id), latest.pluck(:id)
    assert_equal %w[latest views_desc], Listing::SORTS.keys
  end

  test "sorted_by most viewed" do
    listings(:cheap_silks).update_columns(views_count: 12)
    listings(:active_wand).update_columns(views_count: 5)
    listings(:expensive_deck).update_columns(views_count: 3)

    ordered = Listing.active.sorted_by("views_desc")
    assert_equal [
      listings(:cheap_silks),
      listings(:active_wand),
      listings(:expensive_deck)
    ], ordered.to_a
    assert_equal "Most viewed", Listing::SORTS["views_desc"]
  end

  test "sorted_by most viewed breaks ties with newest first" do
    older = listings(:cheap_silks)
    newer = listings(:expensive_deck)
    older.update_columns(views_count: 7, created_at: 2.days.ago)
    newer.update_columns(views_count: 7, created_at: 1.day.ago)
    listings(:active_wand).update_columns(views_count: 1, created_at: Time.current)

    ordered = Listing.active.sorted_by("views_desc")
    assert_equal [ newer, older, listings(:active_wand) ], ordered.to_a
  end

  test "approving an old draft lists it as newest" do
    stale = listings(:draft_item)
    stale.update_columns(created_at: 3.weeks.ago, updated_at: 3.weeks.ago)
    stale.update!(status: "pending")
    listings(:active_wand).update_columns(created_at: 1.day.ago, published_at: 1.day.ago)
    listings(:expensive_deck).update_columns(created_at: 2.days.ago, published_at: 2.days.ago)
    listings(:cheap_silks).update_columns(created_at: 3.days.ago, published_at: 3.days.ago)

    stale.approve!(category: "cards")

    assert stale.reload.published_at.present?
    assert_operator stale.published_at, :>, 1.minute.ago
    assert_equal stale, Listing.active.newest.first
    assert_equal stale, Listing.active.sorted_by("latest").first
  end

  test "editing a live listing does not change published_at" do
    listing = listings(:active_wand)
    listing.update_columns(published_at: 1.week.ago)
    was = listing.reload.published_at

    listing.update!(title: "Still the same listing")
    assert_equal was.to_i, listing.reload.published_at.to_i
  end

  test "sorted_by pins featured listings first regardless of sort" do
    cheap = listings(:cheap_silks)
    expensive = listings(:expensive_deck)
    cheap.update_columns(featured: true, views_count: 0)
    expensive.update_columns(featured: false, views_count: 50)

    assert_equal cheap, Listing.active.sorted_by("views_desc").first
    assert_equal cheap, Listing.active.sorted_by("latest").first
    assert_equal cheap, Listing.active.featured_first.newest.first
  end

  test "becoming sold clears featured" do
    listing = listings(:active_wand)
    listing.update!(featured: true)

    listing.update!(status: "sold")
    assert_not listing.reload.featured?
  end

  test "sold listings cannot be featured" do
    listing = listings(:sold_item)

    error = assert_raises(RuntimeError) { listing.feature! }
    assert_match(/sold/i, error.message)
    assert_not listing.reload.featured?
  end

  test "featuring a listing replaces the previous featured listing" do
    first = listings(:active_wand)
    second = listings(:cheap_silks)

    first.feature!
    assert first.reload.featured?
    assert_not second.reload.featured?

    second.feature!
    assert_not first.reload.featured?
    assert second.reload.featured?
    assert_equal 1, Listing.where(featured: true).count
  end

  test "featuring the same listing again keeps a single featured listing" do
    listing = listings(:active_wand)
    listing.feature!
    listing.feature!

    assert listing.reload.featured?
    assert_equal 1, Listing.where(featured: true).count
  end

  test "feature! persists even when the listing is invalid" do
    listing = listings(:active_wand)
    listing.title = ""
    assert_not listing.valid?

    listing.feature!

    assert listing.reload.featured?
    assert_equal "Used ebony wand", listing.title
  end

  test "any listing can be marked rare without replacing others" do
    first = listings(:active_wand)
    second = listings(:cheap_silks)

    first.mark_rare!
    second.mark_rare!

    assert first.reload.rare?
    assert second.reload.rare?
    assert_equal 2, Listing.where(rare: true).count

    first.unmark_rare!
    assert_not first.reload.rare?
    assert second.reload.rare?
  end

  test "price_dollars setter" do
    listing = listings(:active_wand)
    listing.price_dollars = "42.50"
    assert_equal 4250, listing.price_cents
  end

  test "optional shipping fee is added to listing total" do
    listing = listings(:active_wand)
    assert_equal 0, listing.shipping_cents
    assert_equal listing.price_cents, listing.total_cents

    listing.shipping_dollars = "8.50"
    assert_equal 850, listing.shipping_cents
    assert_equal 850, listing.shipping_us_cents
    assert_equal 850, listing.shipping_ca_cents
    assert_equal listing.price_cents + 850, listing.total_cents
    assert listing.charged_shipping?

    listing.shipping_dollars = ""
    assert_equal 0, listing.shipping_cents
    assert_not listing.charged_shipping?
  end

  test "flat shipping fee is the listing total add-on" do
    listing = listings(:active_wand)
    listing.shipping_dollars = "8.00"
    listing.valid?

    assert_equal 800, listing.shipping_cents
    assert_equal 800, listing.shipping_us_cents
    assert_equal 800, listing.shipping_ca_cents
    assert_equal listing.price_cents + 800, listing.total_cents
  end

  test "free shipping zeros the fee and is not charged shipping" do
    listing = listings(:active_wand)
    listing.shipping_dollars = "8.00"
    listing.free_shipping = true
    assert listing.valid?

    assert listing.free_shipping?
    assert_equal 0, listing.shipping_cents
    assert_equal 0, listing.shipping_us_cents
    assert_equal 0, listing.shipping_ca_cents
    assert_not listing.charged_shipping?
    assert_equal listing.price_cents, listing.total_cents
  end

  test "sold listings are viewable but not listed as for sale" do
    listing = listings(:sold_item)
    assert listing.publicly_viewable?
    assert_not listing.publicly_visible?
    assert listings(:active_wand).publicly_viewable?
    assert_not listings(:draft_item).publicly_viewable?
  end

  test "relistable after the only paid order is refunded" do
    listing = listings(:sold_item)
    assert listing.sold?
    assert_not listing.relistable?

    Orders::MarkRefunded.call(orders(:paid_sale))
    listing.reload
    listing.photos.attach(
      io: File.open(sample_photo_path, "rb"),
      filename: "sample.jpg",
      content_type: "image/jpeg"
    ) unless listing.photos.attached?

    assert listing.relistable?
    listing.relist!
    assert listing.reload.active?
    assert_not listing.relistable?
  end

  test "notifies followers when listing goes live" do
    listing = listings(:draft_item)
    assert_difference -> { users(:buyer).notifications.where(kind: "new_listing").count }, 1 do
      listing.update!(status: "active")
    end
  end

  test "notifies admin when listing is submitted for approval" do
    admin = users(:admin)
    admin.update!(email_address: AppConfig.admin_notify_email)

    listing = listings(:draft_item)
    assert_not_equal admin.id, listing.user_id

    assert_difference -> { admin.notifications.where(kind: "listing_pending").count }, 1 do
      listing.update!(status: "pending", title: "Admin should review this listing")
    end

    note = admin.notifications.where(kind: "listing_pending").order(:id).last
    assert_match "Admin should review this listing", note.title
    assert_equal Rails.application.routes.url_helpers.listing_path(listing), note.url
  end

  test "emails admins when listing is submitted for approval" do
    admin = users(:admin)
    admin.update!(email_address: AppConfig.admin_notify_email)
    listing = listings(:draft_item)

    assert_emails 1 do
      listing.update!(status: "pending", title: "Email the admin about this")
    end
    email = ActionMailer::Base.deliveries.last
    assert_equal [ admin.email_address ], email.to
    assert_match "Email the admin about this", email.subject
  end

  test "does not email the seller about their own pending listing" do
    users(:admin).update!(role: "member")
    seller = users(:seller)
    seller.update!(role: "admin", email_address: AppConfig.admin_notify_email)
    listing = listings(:draft_item)
    assert_equal seller, listing.user

    assert_no_emails do
      listing.update!(status: "pending", title: "Seller is the only admin")
    end
  end

  test "notifies seller when listing is created already active" do
    seller = users(:other_seller)

    assert_difference -> { seller.notifications.where(kind: "system").count }, 1 do
      listing = Listing.new(
        user: seller,
        title: "Created active listing",
        created_by: "Test Creator",
        description: "Live now",
        condition: "good",
        price_cents: 2_500,
        currency: "USD",
        status: "active"
      )
      listing.photos.attach(io: File.open(sample_photo_path, "rb"), filename: "sample.jpg", content_type: "image/jpeg")
      listing.save!
    end
  end

  test "approve moves pending listing to active and notifies followers" do
    listing = listings(:draft_item)
    listing.update!(status: "pending")
    listing.photos.attach(io: File.open(sample_photo_path, "rb"), filename: "sample.jpg", content_type: "image/jpeg") unless listing.photos.attached?

    assert_difference -> { users(:buyer).notifications.where(kind: "new_listing").count }, 1 do
      listing.approve!(category: "cards")
    end
    assert listing.reload.active?
    assert_equal "cards", listing.category
  end

  test "emails the seller when a pending listing is approved" do
    listing = listings(:draft_item)
    listing.update!(status: "pending", title: "Ready for the floor")

    assert_emails 1 do
      listing.approve!(category: "other")
    end
    email = ActionMailer::Base.deliveries.last
    assert_equal [ listing.user.email_address ], email.to
    assert_match "Ready for the floor", email.subject
  end

  test "does not email the seller when a listing is created already active" do
    seller = users(:other_seller)

    assert_no_emails do
      listing = Listing.new(
        user: seller,
        title: "Seeded live listing",
        created_by: "Test Creator",
        description: "Live now",
        condition: "good",
        price_cents: 2_500,
        currency: "USD",
        status: "active"
      )
      listing.photos.attach(io: File.open(sample_photo_path, "rb"), filename: "sample.jpg", content_type: "image/jpeg")
      listing.save!
    end
  end

  test "approve clears pending approval alerts for that listing" do
    admin = users(:admin)
    admin.update!(email_address: AppConfig.admin_notify_email)
    listing = listings(:draft_item)
    listing.update!(status: "pending", title: "Needs review then approve")
    listing.photos.attach(io: File.open(sample_photo_path, "rb"), filename: "sample.jpg", content_type: "image/jpeg") unless listing.photos.attached?

    assert Notification.exists?(kind: "listing_pending", notifiable: listing)
    listing.approve!(category: "books")
    assert_not Notification.exists?(kind: "listing_pending", notifiable: listing)
    assert listing.reload.active?
  end

  test "approve requires a category" do
    listing = listings(:draft_item)
    listing.update!(status: "pending")
    error = assert_raises(RuntimeError) { listing.approve! }
    assert_match(/category/i, error.message)
    assert listing.reload.pending?
  end

  test "reject returns pending listing to draft and notifies seller" do
    listing = listings(:draft_item)
    listing.update!(status: "pending")
    seller = listing.user

    assert_emails 1 do
      assert_difference -> { seller.notifications.where(kind: "system").count }, 1 do
        listing.reject!(reason: "Needs clearer photos")
      end
    end
    assert listing.reload.draft?
    note = seller.notifications.where(kind: "system").order(:id).last
    assert_match(/Not approved/i, note.title)
    assert_match(/clearer photos/i, note.body)
    email = ActionMailer::Base.deliveries.last
    assert_equal [ seller.email_address ], email.to
    assert_match(/clearer photos/i, email.body.encoded)
  end

  test "return_to_draft moves a live listing to draft and notifies the seller" do
    listing = listings(:active_wand)
    listing.update!(featured: true)
    seller = listing.user
    offer = Offer.create!(
      listing: listing,
      buyer: users(:buyer),
      seller: seller,
      amount_cents: listing.price_cents - 500,
      last_offered_by: "buyer"
    )

    assert_emails 1 do
      assert_difference -> { seller.notifications.where(kind: "system").count }, 1 do
        listing.return_to_draft!(reason: "Photos look AI generated")
      end
    end

    assert listing.reload.draft?
    assert_not listing.featured?
    assert_equal "cancelled", offer.reload.status
    note = seller.notifications.where(kind: "system").order(:id).last
    assert_match(/Returned to draft/i, note.title)
    assert_match(/AI generated/i, note.body)
    email = ActionMailer::Base.deliveries.last
    assert_equal [ seller.email_address ], email.to
    assert_match(/returned to draft/i, email.subject)
    assert_match(/AI generated/i, email.body.encoded)
  end

  test "return_to_draft can send a removed listing back to draft" do
    listing = listings(:cheap_silks)
    listing.soft_remove!

    listing.return_to_draft!
    assert listing.reload.draft?
  end

  test "return_to_draft rejects sold listings" do
    listing = listings(:sold_item)
    error = assert_raises(RuntimeError) { listing.return_to_draft! }
    assert_match(/sold/i, error.message)
    assert listing.reload.sold?
  end

  test "return_to_draft rejects listings that are already drafts" do
    listing = listings(:draft_item)
    error = assert_raises(RuntimeError) { listing.return_to_draft! }
    assert_match(/already a draft/i, error.message)
    assert listing.reload.draft?
  end

  test "reject clears pending approval alerts for that listing" do
    admin = users(:admin)
    admin.update!(email_address: AppConfig.admin_notify_email)
    listing = listings(:draft_item)
    listing.update!(status: "pending", title: "Needs review then reject")
    listing.photos.attach(io: File.open(sample_photo_path, "rb"), filename: "sample.jpg", content_type: "image/jpeg") unless listing.photos.attached?

    assert Notification.exists?(kind: "listing_pending", notifiable: listing)
    listing.reject!
    assert_not Notification.exists?(kind: "listing_pending", notifiable: listing)
  end

  test "does not notify when staying active" do
    listing = listings(:active_wand)
    assert_no_difference -> { Notification.where(kind: "new_listing").count } do
      listing.update!(title: "Used ebony wand (updated)")
    end
  end

  test "does not notify when saving draft" do
    seller = users(:seller)
    assert_no_difference -> { Notification.where(kind: "new_listing").count } do
      listing = Listing.new(
        user: seller,
        title: "Still a draft",
        condition: "good",
        price_cents: 2_000,
        currency: "USD",
        status: "draft"
      )
      listing.photos.attach(io: File.open(sample_photo_path, "rb"), filename: "sample.jpg", content_type: "image/jpeg")
      listing.save!
    end
  end

  test "draft allows zero photos" do
    listing = Listing.new(
      user: users(:seller),
      title: "No photo yet",
      condition: "good",
      price_cents: 2_000,
      currency: "USD",
      status: "draft"
    )
    assert listing.valid?
  end

  test "active requires at least one photo" do
    listing = Listing.new(
      user: users(:seller),
      title: "No photo",
      created_by: "Test Creator",
      condition: "good",
      price_cents: 2_000,
      currency: "USD",
      status: "active"
    )
    assert_not listing.valid?
    assert_includes listing.errors[:photos], "must include at least one photo"
  end

  test "rejects more than three photos" do
    listing = listings(:active_wand)
    3.times do
      listing.photos.attach(
        io: File.open(sample_photo_path, "rb"),
        filename: "extra.jpg",
        content_type: "image/jpeg"
      )
    end
    assert_not listing.valid?
    assert_match(/at most 3/i, listing.errors[:photos].to_sentence)
  end

  test "cannot remove last photo" do
    listing = listings(:active_wand)
    only_id = listing.photos.attachments.first.id
    assert_not listing.remove_photos_by_ids!([ only_id ])
    assert_match(/at least one/i, listing.errors[:photos].to_sentence)
    assert listing.photos.attached?
  end

  test "can reorder photos" do
    listing = listings(:active_wand)
    listing.photos.attach(
      io: File.open(sample_photo_path, "rb"),
      filename: "second.jpg",
      content_type: "image/jpeg"
    )
    ids = listing.photos.attachments.pluck(:id)
    listing.apply_photo_order!(ids.reverse)
    assert_equal ids.reverse, listing.reload.ordered_photo_attachments.map(&:id)
  end
end
