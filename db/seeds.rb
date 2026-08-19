# Never seed production — demos only (password123, fake listings).
if Rails.env.production?
  abort "Refusing to seed production. Create an admin in the console instead."
end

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
  country_code: "US",
  tos_accepted_at: Time.current
)
admin.save!

josh_admin = User.find_or_initialize_by(email_address: "joshzandman@gmail.com")
josh_admin.assign_attributes(
  password: "password123",
  password_confirmation: "password123",
  first_name: "Josh",
  last_name: "Zandman",
  role: "admin",
  paypal_email: "joshzandman-paypal@example.com",
  country_code: "US",
  tos_accepted_at: Time.current
)
josh_admin.save!

seller = User.find_or_initialize_by(email_address: "seller@magictrade.local")
seller.assign_attributes(
  password: "password123",
  password_confirmation: "password123",
  first_name: "Demo",
  last_name: "Seller",
  role: "member",
  paypal_email: "seller-paypal@example.com",
  country_code: "US",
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
  country_code: "US",
  tos_accepted_at: Time.current,
  ship_to_name: "Demo Buyer",
  ship_to_line1: "123 Oak St",
  ship_to_city: "Austin",
  ship_to_state: "TX",
  ship_to_postal_code: "78701"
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
  country_code: "US",
  tos_accepted_at: Time.current
)
seller_two.save!

# sold: true → listing marked sold + paid order + 5★ rating from buyer
products = [
  {
    seller: seller,
    title: "Used card gimmick — demo listing",
    description: "Demo listing for local development. Solid worker, some edge wear. Not a real sale.",
    condition: "good",
    price_cents: 2_500,
    created_by: "Paul Harris",
    image: "07-cards.jpg"
  },
  {
    seller: seller,
    title: "Close-up magic wallet (used)",
    description: "Leather close-up wallet and pad. Light wear on corners, gimmick intact. Great for restaurant work.",
    condition: "good",
    price_cents: 4_500,
    created_by: "Ken Brooke",
    image: "01-wallet.jpg",
    sold: true,
    sold_days_ago: 12
  },
  {
    seller: seller,
    title: "Stage top hat + white gloves",
    description: "Classic black top hat with a pair of white dress gloves. Hat shows light stage use; gloves laundered.",
    condition: "poor",
    price_cents: 6_500,
    created_by: "Chung Ling Soo",
    image: "02-hat.jpg"
  },
  {
    seller: seller_two,
    title: "Sponge ball set (full set)",
    description: "Bright foam sponge balls for comedy / kid shows. Clean and soft. Includes original pouch.",
    condition: "like_new",
    price_cents: 1_800,
    created_by: "Albert Goshman",
    image: "03-sponge.jpg",
    sold: true,
    sold_days_ago: 8
  },
  {
    seller: seller_two,
    title: "Jewel-tone silk set (12)",
    description: "Dozen 18\" silks in mixed jewel tones. One silk has a tiny snag (photo shows best ones).",
    condition: "good",
    price_cents: 2_200,
    created_by: "Duane Henry",
    image: "04-silks.jpg"
  },
  {
    seller: seller,
    title: "Linking rings — 8\" stainless",
    description: "Classic linking rings set. Polished, no deep scratches. Ready for stage or parlor.",
    condition: "good",
    price_cents: 5_500,
    created_by: "Jack Miller",
    image: "05-rings.jpg",
    sold: true,
    sold_days_ago: 5
  },
  {
    seller: seller_two,
    title: "Brass coin set + half dollars",
    description: "Brass coin set with half-dollar shells. Used for close-up; still looks sharp under lights.",
    condition: "like_new",
    price_cents: 7_500,
    created_by: "David Roth",
    image: "06-coins.jpg",
    sold: true,
    sold_days_ago: 3
  },
  {
    seller: seller,
    title: "Marked deck worker (used)",
    description: "Professional marked deck, lightly used for walkaround. Cards still spring well. No teaching included.",
    condition: "good",
    price_cents: 3_200,
    created_by: "Ted Lesley",
    image: "07-cards.jpg"
  },
  {
    seller: seller_two,
    title: "Ebony wand with silver tips",
    description: "Hand-finished wand. Tip plating intact. Perfect parlor / stage accent piece.",
    condition: "like_new",
    price_cents: 4_000,
    created_by: "Dai Vernon",
    image: "08-wand.jpg"
  },
  {
    seller: seller,
    title: "Close-up magic hardcover (used)",
    description: "Well-kept hardcover with ribbon marker. Notes in pencil on a few pages. Solid reference volume.",
    condition: "poor",
    price_cents: 2_800,
    created_by: "Harry Lorayne",
    image: "09-book.jpg"
  },
  {
    seller: josh_admin,
    title: "Chop cup set (used)",
    description: "Copper chop cup with two balls and a final load. Dent on the rim, gimmick solid.",
    condition: "good",
    price_cents: 3_800,
    created_by: "Don Alan",
    image: "03-sponge.jpg"
  },
  {
    seller: josh_admin,
    title: "Thumb tip collection (6)",
    description: "Mixed vinyl and plastic tips in common sizes. A couple are stained from flash paper.",
    condition: "good",
    price_cents: 1_400,
    created_by: "Laurie Ireland",
    image: "10-cardcase.jpg"
  },
  {
    seller: josh_admin,
    title: "Fire wallet (used)",
    description: "Classic fire wallet. Flint still sparks. Leather is worn at the fold.",
    condition: "poor",
    price_cents: 2_600,
    created_by: "Patrick Page",
    image: "01-wallet.jpg"
  },
  {
    seller: josh_admin,
    title: "Okito box set",
    description: "Brass Okito and Boston boxes with a stack of half dollars. Tight fit, no dents.",
    condition: "like_new",
    price_cents: 6_200,
    created_by: "Okito",
    image: "06-coins.jpg"
  },
  {
    seller: josh_admin,
    title: "Cigarette vanish holder",
    description: "Sleeve holder for a vanish/reproduction. Spring is still snappy.",
    condition: "good",
    price_cents: 1_900,
    created_by: "Jack Hughes",
    image: "10-cardcase.jpg"
  },
  {
    seller: josh_admin,
    title: "Cups and balls — copper",
    description: "Three copper cups with four cork balls. One cup has a light scuff.",
    condition: "good",
    price_cents: 8_500,
    created_by: "Paul Fox",
    image: "03-sponge.jpg",
    sold: true,
    sold_days_ago: 18
  },
  {
    seller: josh_admin,
    title: "Himber wallet (used)",
    description: "Leather Himber wallet. Lock still true. Corners show carry wear.",
    condition: "good",
    price_cents: 5_200,
    created_by: "Richard Himber",
    image: "01-wallet.jpg",
    sold: true,
    sold_days_ago: 14
  },
  {
    seller: josh_admin,
    title: "Mentalism peek wallet",
    description: "Slim peek wallet for walkaround. Window is clean, no peeling.",
    condition: "like_new",
    price_cents: 4_800,
    created_by: "Max Maven",
    image: "01-wallet.jpg",
    sold: true,
    sold_days_ago: 9
  },
  {
    seller: josh_admin,
    title: "Color changing knives",
    description: "Standard color changing knife set. Blades still bright.",
    condition: "good",
    price_cents: 2_400,
    created_by: "José de la Torre",
    image: "06-coins.jpg",
    sold: true,
    sold_days_ago: 6
  },
  {
    seller: josh_admin,
    title: "Svengali deck lot (3)",
    description: "Three used Svengali decks. One is short, two still riffle cleanly.",
    condition: "poor",
    price_cents: 1_600,
    created_by: "Burling Hull",
    image: "07-cards.jpg",
    sold: true,
    sold_days_ago: 2
  },
  {
    seller: josh_admin,
    title: "Rope routine props",
    description: "Cut-and-restored rope extras. Need to photograph the extra pieces.",
    condition: "good",
    price_cents: 1_200,
    created_by: "Slydini",
    image: "04-silks.jpg",
    status: "draft"
  },
  {
    seller: josh_admin,
    title: "Flash paper tin",
    description: "Half-used tin. Keeping this as a draft until I confirm shipping rules.",
    condition: "good",
    price_cents: 900,
    created_by: "Unknown maker",
    image: "10-cardcase.jpg",
    status: "draft"
  },
  {
    seller: josh_admin,
    title: "Diminishing cards",
    description: "Mechanical diminishing card set. Mechanism works; cards are a little bowed.",
    condition: "good",
    price_cents: 3_400,
    created_by: "Prof. Hoffmann",
    image: "07-cards.jpg",
    status: "pending"
  },
  {
    seller: josh_admin,
    title: "Malini egg bag",
    description: "Black velvet egg bag with wooden egg. Lining is intact.",
    condition: "good",
    price_cents: 4_100,
    created_by: "Max Malini",
    image: "04-silks.jpg",
    status: "pending"
  },
  {
    seller: josh_admin,
    title: "Coin pail (used)",
    description: "Chrome coin pail for a miser’s dream. A few dings, nothing sharp.",
    condition: "good",
    price_cents: 7_200,
    created_by: "T. Nelson Downs",
    image: "06-coins.jpg",
    status: "pending"
  },
  {
    seller: josh_admin,
    title: "Rising card houlette",
    description: "Wooden houlette for a rising card. Finish is original, no cracks.",
    condition: "like_new",
    price_cents: 5_600,
    created_by: "Howard Thurston",
    image: "09-book.jpg",
    status: "pending"
  },
  {
    seller: josh_admin,
    title: "Linking finger rings",
    description: "Himber-style linking finger rings. Lock is tight.",
    condition: "like_new",
    price_cents: 9_500,
    created_by: "Richard Himber",
    image: "05-rings.jpg",
    status: "pending"
  }
]

# Ensure these demo listings are present with photos (re-seed friendly).
# Draft first so photo validation allows an empty attach, then publish/sold.
products.each do |attrs|
  listing = Listing.find_or_initialize_by(user: attrs[:seller], title: attrs[:title])
  listing.assign_attributes(
    description: attrs[:description],
    created_by: attrs.fetch(:created_by),
    condition: attrs[:condition],
    price_cents: attrs[:price_cents],
    currency: "USD",
    status: "draft",
    product_url: nil
  )
  listing.save!
  attach_seed_photo!(listing, images_dir.join(attrs[:image]))
  target_status = if attrs[:sold]
    "sold"
  else
    attrs[:status].presence || "active"
  end
  listing.update!(status: target_status)
end

# Paid sales + 5★ ratings for sold demo listings
products.select { |p| p[:sold] }.each_with_index do |attrs, index|
  listing = Listing.find_by!(user: attrs[:seller], title: attrs[:title])
  paid_at = (attrs[:sold_days_ago] || (index + 2)).days.ago

  order = Order.find_or_initialize_by(listing: listing, buyer: buyer)
  order.assign_attributes(
    seller: listing.user,
    amount_cents: listing.price_cents,
    currency: listing.currency,
    status: "paid",
    paypal_order_id: "SEED-PAID-#{listing.id}",
    paypal_capture_id: "SEED-CAPTURE-#{listing.id}",
    paid_at: paid_at,
    tos_accepted_at: paid_at,
    ship_to_name: "Demo Buyer",
    ship_to_line1: "123 Oak St",
    ship_to_city: "Austin",
    ship_to_state: "TX",
    ship_to_postal_code: "78701",
    ship_to_country: "US"
  )
  order.save!

  rating = Rating.find_or_initialize_by(order: order)
  rating.assign_attributes(
    listing: listing,
    buyer: buyer,
    seller: listing.user,
    score: 5
  )
  rating.save!
end

# Keep completed_sales_count in sync with paid orders
[ seller, seller_two, josh_admin ].each do |user|
  user.update!(completed_sales_count: Order.paid.where(seller: user).count)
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
puts "Seeded users: admin@magictrade.local / joshzandman@gmail.com / seller@ / maya@ / buyer@ (password: password123)"
puts "Active listings with photos: #{photo_count}/#{Listing.active.count}"
puts "Sold listings: #{Listing.sold.count}"
puts "Paid orders: #{Order.paid.count} · 5★ ratings: #{Rating.where(score: 5).count}"
puts "Demo Seller avg: #{seller.reload.average_rating} (#{seller.ratings_count}) · Maya avg: #{seller_two.reload.average_rating} (#{seller_two.ratings_count})"
puts "Josh listings: #{josh_admin.listings.group(:status).count.sort.to_h}"
