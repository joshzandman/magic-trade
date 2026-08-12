class Listing < ApplicationRecord
  include Photos
  include PublishNotifications

  belongs_to :user
  has_many :orders, dependent: :restrict_with_exception
  has_many :wishlist_items, dependent: :destroy
  has_many :conversations, dependent: :destroy
  has_many :listing_flags, dependent: :destroy
  has_many :ratings, dependent: :destroy

  CONDITIONS = {
    "like_new" => "Like new",
    "good" => "Good",
    "poor" => "Poor"
  }.freeze

  STATUSES = %w[draft active sold removed].freeze

  MIN_PRICE_CENTS = 100
  MAX_PRICE_CENTS = 500_000
  MAX_PHOTOS = 3

  # Draft shells may start with a blank title/price so photos can upload first.
  # Publishing / non-draft rows still require a real title and price.
  validates :title, length: { maximum: 120 }, allow_blank: true
  validates :title, presence: true, unless: :draft?
  validates :description, length: { maximum: 5_000 }, allow_blank: true
  validates :condition, inclusion: { in: CONDITIONS.keys }
  validates :status, inclusion: { in: STATUSES }
  validates :price_cents, numericality: {
    only_integer: true,
    greater_than_or_equal_to: MIN_PRICE_CENTS,
    less_than_or_equal_to: MAX_PRICE_CENTS
  }, allow_nil: true
  validates :price_cents, presence: true, unless: :draft?
  validates :currency, presence: true

  SORTS = {
    "latest" => "Latest",
    "price_desc" => "Most expensive",
    "price_asc" => "Least expensive"
  }.freeze

  scope :active, -> { where(status: "active") }
  scope :sold, -> { where(status: "sold") }
  scope :profile_visible, -> { where(status: %w[active sold]) }
  scope :newest, -> { order(created_at: :desc) }
  scope :price_high_to_low, -> { order(price_cents: :desc, created_at: :desc) }
  scope :price_low_to_high, -> { order(price_cents: :asc, created_at: :desc) }

  def self.sorted_by(key)
    case key.to_s
    when "price_desc" then price_high_to_low
    when "price_asc" then price_low_to_high
    else newest
    end
  end

  # Abandoned "Sell" shells: draft, blank title, no photos, no description.
  def self.purge_empty_drafts_for!(user)
    return if user.blank?

    user.listings.where(status: "draft").find_each do |listing|
      next if listing.title.present?
      next if listing.description.present?
      next if listing.photos.attached?

      listing.destroy
    end
  end

  # Case-insensitive search across title, description, and seller name.
  def self.search(query)
    q = query.to_s.strip
    return none if q.blank?

    term = "%#{sanitize_sql_like(q.downcase)}%"
    active
      .left_joins(:user)
      .where(
        <<~SQL.squish,
          LOWER(listings.title) LIKE :term
          OR LOWER(COALESCE(listings.description, '')) LIKE :term
          OR LOWER(COALESCE(users.first_name, '')) LIKE :term
          OR LOWER(COALESCE(users.last_name, '')) LIKE :term
          OR LOWER(COALESCE(users.name, '')) LIKE :term
        SQL
        term: term
      )
      .distinct
  end

  def price_dollars
    return if price_cents.nil?

    price_cents / 100.0
  end

  def price_dollars=(value)
    if value.blank?
      self.price_cents = nil
      return
    end

    self.price_cents = (BigDecimal(value.to_s) * 100).round
  rescue ArgumentError, TypeError
    self.price_cents = nil
  end

  def condition_label
    CONDITIONS[condition] || condition.to_s.humanize
  end

  def draft?
    status == "draft"
  end

  def active?
    status == "active"
  end

  def sold?
    status == "sold"
  end

  def removed?
    status == "removed"
  end

  def owned_by?(user)
    user.present? && user_id == user.id
  end

  def publishable?
    user.can_sell? && title.present? && price_cents.present? && photos.attached?
  end

  # Soft-remove is allowed only when no completed purchase exists.
  def purchased?
    sold? || orders.where(status: "paid").exists?
  end

  def removable?
    !purchased? && !removed?
  end

  # Public browse/show only for active listings; sold/removed stay in DB for admin.
  def publicly_visible?
    active?
  end

  def soft_remove!
    raise "Listing cannot be removed" unless removable?

    update_column(:status, "removed")
  end
end
