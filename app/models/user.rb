class User < ApplicationRecord
  include User::Banner
  include ShippingAddress

  has_secure_password
  has_many :sessions, dependent: :destroy
  has_one :presence, dependent: :delete
  has_many :listings, dependent: :destroy
  has_many :orders_as_buyer, class_name: "Order", foreign_key: :buyer_id, inverse_of: :buyer, dependent: :restrict_with_exception
  has_many :orders_as_seller, class_name: "Order", foreign_key: :seller_id, inverse_of: :seller, dependent: :restrict_with_exception
  has_many :wishlist_items, dependent: :destroy
  has_many :wishlist_listings, through: :wishlist_items, source: :listing
  has_many :notifications, dependent: :destroy
  has_many :listing_flags, dependent: :destroy
  has_many :ratings_as_buyer, class_name: "Rating", foreign_key: :buyer_id, inverse_of: :buyer, dependent: :destroy
  has_many :ratings_as_seller, class_name: "Rating", foreign_key: :seller_id, inverse_of: :seller, dependent: :destroy
  has_many :conversations_as_buyer, class_name: "Conversation", foreign_key: :buyer_id, inverse_of: :buyer, dependent: :destroy
  has_many :conversations_as_seller, class_name: "Conversation", foreign_key: :seller_id, inverse_of: :seller, dependent: :destroy
  has_many :messages, dependent: :destroy
  has_one :support_thread, dependent: :destroy
  has_many :support_messages, dependent: :destroy
  has_many :offers_as_buyer, class_name: "Offer", foreign_key: :buyer_id, inverse_of: :buyer, dependent: :destroy
  has_many :offers_as_seller, class_name: "Offer", foreign_key: :seller_id, inverse_of: :seller, dependent: :destroy
  has_many :saved_searches, dependent: :destroy

  has_many :active_follows, class_name: "Follow", foreign_key: :follower_id, dependent: :destroy, inverse_of: :follower
  has_many :passive_follows, class_name: "Follow", foreign_key: :followed_id, dependent: :destroy, inverse_of: :followed
  has_many :following, through: :active_follows, source: :followed
  has_many :followers, through: :passive_follows, source: :follower

  ROLES = %w[member admin].freeze
  COUNTRY_CODES = Geo::Restriction::ALLOWED_COUNTRIES
  USERNAME_FORMAT = /\A[a-z][a-z0-9\-]{0,28}[a-z0-9]\z/
  USERNAME_ROUTE = /[a-z][a-z0-9\-]{0,29}/
  RESERVED_USERNAMES = %w[
    session sessions presence password passwords registration registrations
    profile profiles my_listings users user listings listing orders order
    offers offer saved_searches saved_search wishlist wishlist_items
    notifications notification conversations conversation support
    support_messages purchases sold webhooks admin terms privacy
    search up assets rails login logout signup signin sign-up sign-in
    iso browse help about settings account accounts dashboard live
    how-it-works how_it_works favicon robots sitemap api new edit
    followers follower
  ].freeze

  scope :admins, -> { where(role: "admin") }
  scope :banned, -> { where.not(banned_at: nil) }
  scope :not_banned, -> { where(banned_at: nil) }
  scope :deleted, -> { where.not(deleted_at: nil) }
  scope :not_deleted, -> { where(deleted_at: nil) }

  def self.search(query)
    q = query.to_s.strip
    return all if q.blank?

    term = "%#{sanitize_sql_like(q.downcase)}%"
    where(
      <<~SQL.squish,
        LOWER(users.email_address) LIKE :term
        OR LOWER(COALESCE(users.removed_email, '')) LIKE :term
        OR LOWER(COALESCE(users.name, '')) LIKE :term
        OR LOWER(COALESCE(users.public_name, '')) LIKE :term
        OR LOWER(COALESCE(users.username, '')) LIKE :term
        OR LOWER(COALESCE(users.first_name, '')) LIKE :term
        OR LOWER(COALESCE(users.last_name, '')) LIKE :term
      SQL
      term: term
    )
  end

  # Admins plus the optional ADMIN_NOTIFY_EMAIL account (for in-app moderation alerts).
  def self.admin_recipients
    admin_email = AppConfig.admin_notify_email.to_s.strip.downcase
    scope = admins
    scope = scope.or(where(email_address: admin_email)) if admin_email.present?
    scope
  end

  def self.admin_notify_emails
    emails = admin_recipients.pluck(:email_address)
    extra = AppConfig.admin_notify_email.to_s.strip.downcase
    emails << extra if extra.present?
    emails.map { |e| e.to_s.strip.downcase }.uniq.select(&:present?)
  end

  normalizes :email_address, with: ->(e) { e.strip.downcase }
  normalizes :removed_email, with: ->(e) { e.present? ? e.strip.downcase : e }
  normalizes :paypal_email, with: ->(e) { e.present? ? e.strip.downcase : e }
  normalizes :first_name, with: ->(n) { n.to_s.strip.presence }
  normalizes :last_name, with: ->(n) { n.to_s.strip.presence }
  normalizes :public_name, with: ->(n) { n.to_s.strip.presence }
  normalizes :username, with: ->(u) { u.present? ? User.normalize_username(u) : u }

  validates :email_address, presence: true, uniqueness: true
  validates :role, inclusion: { in: ROLES }
  attr_accessor :usa_confirmed
  attr_accessor :require_usa_confirmation

  validates :country_code, inclusion: { in: COUNTRY_CODES }, allow_blank: true
  validates :country_code, presence: true, on: :create
  validate :usa_residence_confirmed, on: :create, if: :require_usa_confirmation
  validate { validate_shipping_address(required: false) }

  def self.country_options
    COUNTRY_CODES.map { |code| [ Geo::Restriction.country_name(code), code ] }
  end

  def self.reserved_username?(value)
    RESERVED_USERNAMES.include?(normalize_username(value))
  end

  def self.normalize_username(value)
    value.to_s.downcase.gsub(/[^a-z0-9]+/, "-").gsub(/\A-+|-+\z/, "").slice(0, 30)
  end

  def self.unique_username_from(source, exclude_id: nil)
    base = normalize_username(source.to_s.split("@").first)
    base = "member" if base.blank? || reserved_username?(base) || base.length < 2 || base.match?(/\A[^a-z]/)
    candidate = base
    n = 2
    scope = exclude_id ? where.not(id: exclude_id) : all
    while reserved_username?(candidate) || scope.exists?(username: candidate)
      suffix = "-#{n}"
      candidate = "#{base.slice(0, 30 - suffix.length)}#{suffix}"
      n += 1
    end
    candidate
  end

  def self.from_param!(value)
    raw = value.to_s
    user = if raw.match?(/\A\d+\z/)
      find_by(id: raw) || find_by!(username: raw)
    else
      find_by!(username: raw.downcase)
    end
    user
  end

  validates :paypal_email, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_blank: true
  validates :first_name, presence: true, length: { maximum: 80 }
  validates :last_name, presence: true, length: { maximum: 80 }
  validates :public_name, length: { maximum: 80 }, allow_blank: true
  validates :username, presence: true, uniqueness: { case_sensitive: false },
    length: { in: 2..30 }, format: { with: USERNAME_FORMAT, message: "must be letters, numbers, or hyphens" }
  validate :username_not_reserved

  before_validation :assign_username, on: :create
  before_validation :assign_usa_country, on: :create
  before_validation :sync_full_name

  def admin?
    role == "admin"
  end

  def banned?
    banned_at.present?
  end

  def deleted?
    deleted_at.present?
  end

  def inactive?
    banned? || deleted?
  end

  def bannable_by?(actor)
    actor.present? && actor.admin? && !admin? && actor.id != id && !inactive?
  end

  def remove_marketplace_presence!
    listings.where.not(status: %w[sold removed]).update_all(
      status: "removed",
      updated_at: Time.current
    )
    Offer.pending.where("buyer_id = :id OR seller_id = :id", id: id)
      .update_all(status: "cancelled", responded_at: Time.current, updated_at: Time.current)
    saved_searches.delete_all
    wishlist_items.delete_all
  end

  # Operational requirement to publish: a PayPal payee email.
  # Seller Terms are accepted on the listing form (and stored on the user when first accepted).
  def can_sell?
    paypal_email.present?
  end

  # Profiles only offer Follow when the user is (or has been) selling.
  def followable?
    return false if inactive?

    listings.active.exists? || listings.sold.exists? || completed_sales_count.positive?
  end

  def average_rating
    Rating.average_for(self)
  end

  def ratings_count
    Rating.count_for(self)
  end

  def legal_name
    full = [ first_name, last_name ].compact_blank.join(" ")
    full.presence || name.presence || email_address.to_s.split("@").first
  end

  def display_name
    public_name.presence || legal_name
  end

  def to_param
    username.presence || id.to_s
  end

  def country_name
    Geo::Restriction.country_name(country_code)
  end

  # Original email for admin after a member deletes their account.
  def admin_email
    removed_email.presence || email_address
  end

  def following?(other_user)
    return false if other_user.blank?

    following.exists?(other_user.id)
  end

  def wishlisted?(listing)
    return false if listing.blank?

    wishlist_items.exists?(listing_id: listing.id)
  end

  def unread_notifications_count
    notifications.unread.count
  end

  def conversations
    Conversation.for_user(self).recent_first
  end

  def active_conversations
    Conversation.active_for(self).recent_first
  end

  def archived_conversations
    Conversation.archived_for(self).recent_first
  end

  def unread_conversations_count
    Conversation.active_for(self).count { |c| c.unread_for?(self) }
  end

  def unshipped_sales_count
    orders_as_seller.paid.where(shipped_at: nil).count
  end

  private

  def sync_full_name
    composed = [ first_name, last_name ].compact_blank.join(" ")
    self.name = composed if composed.present?
  end

  def assign_username
    return if username.present?

    self.username = self.class.unique_username_from(email_address)
  end

  def assign_usa_country
    self.country_code = "US"
  end

  def usa_residence_confirmed
    return if ActiveModel::Type::Boolean.new.cast(usa_confirmed)

    errors.add(:usa_confirmed, "Please confirm you are based in the United States")
  end

  def username_not_reserved
    return if username.blank?
    return unless self.class.reserved_username?(username)

    errors.add(:username, "is reserved")
  end
end
