class User < ApplicationRecord
  has_secure_password
  has_many :sessions, dependent: :destroy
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

  scope :admins, -> { where(role: "admin") }

  # Admins plus the optional ADMIN_NOTIFY_EMAIL account (for in-app moderation alerts).
  def self.admin_recipients
    admin_email = AppConfig.admin_notify_email.to_s.strip.downcase
    scope = admins
    scope = scope.or(where(email_address: admin_email)) if admin_email.present?
    scope
  end

  normalizes :email_address, with: ->(e) { e.strip.downcase }
  normalizes :paypal_email, with: ->(e) { e.present? ? e.strip.downcase : e }
  normalizes :first_name, with: ->(n) { n.to_s.strip.presence }
  normalizes :last_name, with: ->(n) { n.to_s.strip.presence }

  validates :email_address, presence: true, uniqueness: true
  validates :role, inclusion: { in: ROLES }
  validates :paypal_email, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_blank: true
  validates :first_name, presence: true, length: { maximum: 80 }
  validates :last_name, presence: true, length: { maximum: 80 }

  before_validation :sync_full_name

  def admin?
    role == "admin"
  end

  # Operational requirement to publish: a PayPal payee email.
  # Seller Terms are accepted on the listing form (and stored on the user when first accepted).
  def can_sell?
    paypal_email.present?
  end

  # Profiles only offer Follow when the user is (or has been) selling.
  def followable?
    listings.active.exists? || listings.sold.exists? || completed_sales_count.positive?
  end

  def average_rating
    Rating.average_for(self)
  end

  def ratings_count
    Rating.count_for(self)
  end

  def display_name
    full = [ first_name, last_name ].compact_blank.join(" ")
    full.presence || name.presence || email_address.to_s.split("@").first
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

  private

  def sync_full_name
    composed = [ first_name, last_name ].compact_blank.join(" ")
    self.name = composed if composed.present?
  end
end
