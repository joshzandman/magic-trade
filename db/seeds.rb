images_dir = Rails.root.join("db/seeds/images")

def attach_seed_photo!(listing, path)
  return if listing.photos.attached?
  return unless path && File.exist?(path)

  listing.photos.attach(
    io: File.open(path, "rb"),
    filename: File.basename(path),
    content_type: path.to_s.end_with?(".png") ? "image/png" : "image/jpeg"
  )
end

admin = User.find_or_initialize_by(email_address: "admin@magictrade.local")
admin.assign_attributes(
  password: "password123",
  password_confirmation: "password123",
  first_name: "Admin",
  last_name: "User",
  role: "admin",
  paypal_email: "admin-paypal@example.com",
  tos_accepted_at: Time.current
)
admin.save!

seller = User.find_or_initialize_by(email_address: "seller@magictrade.local")
seller.assign_attributes(
  password: "password123",
  password_confirmation: "password123",
  first_name: "Demo",
  last_name: "Seller",
  role: "member",
  paypal_email: "seller-paypal@example.com",
  tos_accepted_at: Time.current
)
seller.save!

buyer = User.find_or_initialize_by(email_address: "buyer@magictrade.local")
buyer.assign_attributes(
  password: "password123",
  password_confirmation: "password123",
  first_name: "Demo",
  last_name: "Buyer",
  role: "member",
  tos_accepted_at: Time.current
)
buyer.save!

seller_two = User.find_or_initialize_by(email_address: "maya@magictrade.local")
seller_two.assign_attributes(
  password: "password123",
  password_confirmation: "password123",
  first_name: "Maya",
  last_name: "Chen",
  role: "member",
  paypal_email: "maya-paypal@example.com",
  tos_accepted_at: Time.current
)
seller_two.save!

products = [
  {
    seller: seller,
    title: "Used card gimmick — demo listing",
    description: "Demo listing for local development. Solid worker, some edge wear. Not a real sale.",
    condition: "good",
    price_cents: 2_500,
    image: "07-cards.jpg"
  },
  {
    seller: seller,
    title: "Close-up magic wallet (used)",
    description: "Leather close-up wallet and pad. Light wear on corners, gimmick intact. Great for restaurant work.",
    condition: "good",
    price_cents: 4_500,
    image: "01-wallet.jpg"
  },
  {
    seller: seller,
    title: "Stage top hat + white gloves",
    description: "Classic black top hat with a pair of white dress gloves. Hat shows light stage use; gloves laundered.",
    condition: "poor",
    price_cents: 6_500,
    image: "02-hat.jpg"
  },
  {
    seller: seller_two,
    title: "Sponge ball set (full set)",
    description: "Bright foam sponge balls for comedy / kid shows. Clean and soft. Includes original pouch.",
    condition: "like_new",
    price_cents: 1_800,
    image: "03-sponge.jpg"
  },
  {
    seller: seller_two,
    title: "Jewel-tone silk set (12)",
    description: "Dozen 18\" silks in mixed jewel tones. One silk has a tiny snag (photo shows best ones).",
    condition: "good",
    price_cents: 2_200,
    image: "04-silks.jpg"
  },
  {
    seller: seller,
    title: "Linking rings — 8\" stainless",
    description: "Classic linking rings set. Polished, no deep scratches. Ready for stage or parlor.",
    condition: "good",
    price_cents: 5_500,
    image: "05-rings.jpg"
  },
  {
    seller: seller_two,
    title: "Brass coin set + half dollars",
    description: "Brass coin set with half-dollar shells. Used for close-up; still looks sharp under lights.",
    condition: "like_new",
    price_cents: 7_500,
    image: "06-coins.jpg"
  },
  {
    seller: seller,
    title: "Marked deck worker (used)",
    description: "Professional marked deck, lightly used for walkaround. Cards still spring well. No teaching included.",
    condition: "good",
    price_cents: 3_200,
    image: "07-cards.jpg"
  },
  {
    seller: seller_two,
    title: "Ebony wand with silver tips",
    description: "Hand-finished wand. Tip plating intact. Perfect parlor / stage accent piece.",
    condition: "like_new",
    price_cents: 4_000,
    image: "08-wand.jpg"
  },
  {
    seller: seller,
    title: "Close-up magic hardcover (used)",
    description: "Well-kept hardcover with ribbon marker. Notes in pencil on a few pages. Solid reference volume.",
    condition: "poor",
    price_cents: 2_800,
    image: "09-book.jpg"
  }
]

# Ensure these demo listings are present with photos (re-seed friendly)
products.each do |attrs|
  listing = Listing.find_or_initialize_by(user: attrs[:seller], title: attrs[:title])
  listing.assign_attributes(
    description: attrs[:description],
    condition: attrs[:condition],
    price_cents: attrs[:price_cents],
    currency: "USD",
    status: "active",
    product_url: nil
  )
  listing.save!
  attach_seed_photo!(listing, images_dir.join(attrs[:image]))
end

# Attach leftover local-dev listing if present (from earlier smoke tests)
if (pad = Listing.find_by(title: "Used deck switch pad — available"))
  pad.update!(
    description: "Compact deck switch pad. Light pocket wear. Ships flat.",
    condition: "good",
    status: "active",
    product_url: nil
  )
  attach_seed_photo!(pad, images_dir.join("10-cardcase.jpg"))
end

# Demo social graph
Follow.find_or_create_by!(follower: buyer, followed: seller)
Follow.find_or_create_by!(follower: buyer, followed: seller_two)
if (sample = Listing.active.where.not(user: buyer).first)
  WishlistItem.find_or_create_by!(user: buyer, listing: sample)
end

photo_count = Listing.active.count { |l| l.photos.attached? }
puts "Seeded users: admin@ / seller@ / maya@ / buyer@magictrade.local (password: password123)"
puts "Active listings with photos: #{photo_count}/#{Listing.active.count}"
