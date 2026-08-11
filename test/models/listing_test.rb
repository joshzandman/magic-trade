require "test_helper"

class ListingTest < ActiveSupport::TestCase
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

  test "sorted_by latest and price" do
    latest = Listing.active.sorted_by("latest")
    assert_equal Listing.active.newest.pluck(:id), latest.pluck(:id)

    high = Listing.active.sorted_by("price_desc").first
    low = Listing.active.sorted_by("price_asc").first
    assert_equal listings(:expensive_deck), high
    assert_equal listings(:cheap_silks), low
  end

  test "price_dollars setter" do
    listing = listings(:active_wand)
    listing.price_dollars = "42.50"
    assert_equal 4250, listing.price_cents
  end

  test "notifies followers when published" do
    listing = listings(:draft_item)
    assert_difference -> { users(:buyer).notifications.where(kind: "new_listing").count }, 1 do
      listing.update!(status: "active")
    end
  end

  test "notifies admin account when someone else publishes" do
    admin = users(:admin)
    admin.update!(email_address: AppConfig.admin_notify_email)

    listing = listings(:draft_item)
    assert_not_equal admin.id, listing.user_id

    assert_difference -> { admin.notifications.where(kind: "new_listing").count }, 1 do
      listing.update!(status: "active", title: "Admin should see this listing")
    end

    note = admin.notifications.where(kind: "new_listing").order(:id).last
    assert_match "Admin should see this listing", note.title
    assert_match listing.user.display_name, note.title
  end

  test "notifies admin when listing is created already active" do
    admin = users(:admin)
    admin.update!(email_address: AppConfig.admin_notify_email)
    seller = users(:other_seller)

    assert_difference -> { admin.notifications.where(kind: "new_listing").count }, 1 do
      listing = Listing.new(
        user: seller,
        title: "Created active listing",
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

  test "does not notify admin when admin publishes their own listing" do
    admin = users(:admin)
    admin.update!(email_address: AppConfig.admin_notify_email, paypal_email: "admin@paypal.com", tos_accepted_at: Time.current)

    assert_no_difference -> { admin.notifications.where(kind: "new_listing").count } do
      listing = Listing.new(
        user: admin,
        title: "Admin own listing",
        condition: "good",
        price_cents: 2_500,
        currency: "USD",
        status: "active"
      )
      listing.photos.attach(io: File.open(sample_photo_path, "rb"), filename: "sample.jpg", content_type: "image/jpeg")
      listing.save!
    end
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
