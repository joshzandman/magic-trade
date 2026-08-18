class Presence < ApplicationRecord
  TTL = 45.seconds
  JOURNEY_LIMIT = 12

  STATIC_PAGE_LABELS = {
    "/" => "Home",
    "/listings" => "Browse",
    "/listings/new" => "New listing",
    "/how-it-works" => "How it works",
    "/search" => "Search",
    "/wishlist_items" => "Wishlist",
    "/purchases" => "Purchases",
    "/sold" => "Sold",
    "/offers" => "Offers",
    "/saved_searches" => "In search of",
    "/conversations" => "Messages",
    "/notifications" => "Alerts",
    "/profile" => "Profile",
    "/profile/edit" => "Edit profile",
    "/my_listings" => "My listings",
    "/session/new" => "Sign in",
    "/registration/new" => "Sign up",
    "/terms" => "Terms",
    "/privacy" => "Privacy",
    "/support" => "Support",
    "/admin" => "Admin",
    "/admin/live" => "Live"
  }.freeze

  belongs_to :user, optional: true

  validates :user_id, uniqueness: true, allow_nil: true
  validates :guest_token, uniqueness: true, allow_nil: true
  validate :member_or_guest

  scope :online, -> { where("seen_at > ?", TTL.ago).order(seen_at: :desc) }
  scope :members, -> { where.not(user_id: nil) }
  scope :guests, -> { where(user_id: nil) }

  def self.heartbeat!(user: nil, guest_token: nil, path: nil, country_code: nil, city: nil, region: nil)
    rec = if user
      find_or_initialize_by(user: user)
    elsif guest_token.present?
      find_or_initialize_by(guest_token: guest_token.to_s)
    end
    return if rec.blank?

    rec.user = user if user
    rec.guest_token = user ? nil : guest_token.to_s
    rec.path = sanitize_path(path)
    rec.country_code = country_code if country_code.present?
    rec.city = city if city.present?
    rec.region = region if region.present?
    rec.append_journey(rec.path)
    rec.seen_at = Time.current
    rec.save!
    Visit.record!(user: user, guest_token: user ? nil : guest_token)
    prune_stale
    broadcast_presence
    rec
  end

  def self.prune_stale
    where("seen_at <= ?", TTL.ago).delete_all
  end

  def self.broadcast_presence
    Turbo::StreamsChannel.broadcast_replace_to(
      LiveEvent::STREAM,
      target: "admin_live_presence",
      partial: "admin/live/presence",
      locals: presence_locals
    )
  end

  def self.presence_locals
    {
      viewers: online.includes(:user).limit(40),
      member_count: online.members.count,
      guest_count: online.guests.count
    }
  end

  def self.sanitize_path(raw)
    path = raw.to_s.strip
    return "/" if path.blank? || !path.start_with?("/") || path.start_with?("//")

    path.split("?", 2).first.truncate(200)
  end

  def self.page_label(path)
    path = sanitize_path(path)
    return STATIC_PAGE_LABELS[path] if STATIC_PAGE_LABELS.key?(path)

    case path
    when %r{\A/listings/([^/]+)/edit\z}
      listing = find_listing($1)
      listing ? "Edit #{listing.title}" : "Edit listing"
    when %r{\A/listings/([^/]+)\z}
      find_listing($1)&.title || "Listing"
    when %r{\A/conversations/}
      "Messages"
    when %r{\A/offers/}
      "Offer"
    when %r{\A/orders/}
      "Order"
    when %r{\A/admin/}
      "Admin"
    else
      username = path.delete_prefix("/").split("/", 2).first
      if path.count("/") == 1 && username.present?
        User.find_by(username: username)&.display_name || path
      else
        path
      end
    end
  end

  def self.find_listing(key)
    Listing.find_by(slug: key) || (key.match?(/\A\d+\z/) ? Listing.find_by(id: key) : nil)
  end
  private_class_method :find_listing

  def guest?
    user_id.blank?
  end

  def display_name
    return user.display_name if user

    suffix = guest_token.to_s.delete("-").first(4)
    suffix.present? ? "Guest #{suffix}" : "Guest"
  end

  def location_label
    if country_code.to_s.upcase == "US"
      local = [ city.presence, Geo::PlaceLookup.state_abbrev(region).presence || region.presence ].compact
      return local.join(", ") if local.any?
    end

    Geo::CountryNames.name_for(country_code).presence || "Unknown"
  end

  def current_page_label
    self.class.page_label(path)
  end

  def journey_paths
    raw = journey
    raw = JSON.parse(raw) if raw.is_a?(String)
    Array(raw)
  rescue JSON::ParserError
    []
  end

  def journey_labels
    journey_paths.map { |stop| self.class.page_label(stop) }
  end

  def journey_endpoint_labels
    labels = journey_labels
    return labels if labels.size <= 2

    [ labels.first, labels.last ]
  end

  def append_journey(path)
    trail = journey_paths
    return if trail.last == path

    trail << path
    self.journey = trail.last(JOURNEY_LIMIT)
  end

  private

  def member_or_guest
    return if user_id.present? ^ guest_token.present?

    errors.add(:base, "Presence must belong to a member or a guest")
  end
end
