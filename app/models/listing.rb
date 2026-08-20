class Listing < ApplicationRecord
  include Photos
  include PublishNotifications

  belongs_to :user
  has_many :orders, dependent: :restrict_with_exception
  has_many :wishlist_items, dependent: :destroy
  has_many :conversations, dependent: :destroy
  has_many :listing_flags, dependent: :destroy
  has_many :ratings, dependent: :destroy
  has_many :offers, dependent: :destroy
  has_many :listing_views, dependent: :destroy

  CONDITIONS = {
    "like_new" => "Like new",
    "good" => "Good",
    "poor" => "Poor"
  }.freeze

  INSTRUCTIONS = {
    true => "Comes with instructions",
    false => "No instructions included"
  }.freeze

  CONDITION_HINTS = {
    "like_new" => "barely used",
    "good" => "used, still solid",
    "poor" => "obvious wear"
  }.freeze

  STATUSES = %w[draft pending active sold removed].freeze
  CATEGORIES = {
    "cards" => "Cards",
    "coins" => "Coins",
    "books" => "Books",
    "mentalism" => "Mentalism",
    "other" => "Other"
  }.freeze

  MIN_PRICE_CENTS = 100
  MAX_PRICE_CENTS = 500_000
  MAX_RETAIL_PRICE_CENTS = 2_000_000
  MAX_SHIPPING_CENTS = 50_000
  MAX_PHOTOS = 3
  BROWSE_PER_PAGE = 48
  NEWEST_ORDER_SQL = "COALESCE(listings.published_at, listings.created_at) DESC".freeze
  SHIP_TO_COUNTRIES = %w[US CA].freeze
  SLUG_MAX = 80
  SLUG_FORMAT = /\A[a-z0-9]+(?:-[a-z0-9]+)*\z/
  RESERVED_SLUGS = %w[new edit].freeze

  # Draft shells may start with a blank title/price so photos can upload first.
  # Publishing / non-draft rows still require a real title and price.
  validates :title, length: { maximum: 120 }, allow_blank: true
  validates :title, presence: true, unless: :draft?
  validates :created_by, length: { maximum: 80 }, allow_blank: true
  validates :created_by, presence: true, unless: :draft?
  validates :slug, uniqueness: { case_sensitive: false }, allow_blank: true
  validates :slug, presence: true, unless: :draft?
  validates :slug, format: { with: SLUG_FORMAT }, allow_blank: true
  validate :slug_not_reserved
  validates :description, length: { maximum: 5_000 }, allow_blank: true
  validates :demo_video_url, length: { maximum: Listings::DemoVideo::MAX_URL }, allow_blank: true
  validates :demo_video_title, length: { maximum: Listings::DemoVideo::MAX_TITLE }, allow_blank: true
  validate :demo_video_url_must_be_http
  validates :condition, inclusion: { in: CONDITIONS.keys }
  validates :includes_instructions, inclusion: { in: [ true, false ] }
  validates :status, inclusion: { in: STATUSES }
  validates :category, inclusion: { in: CATEGORIES.keys }, allow_blank: true
  validates :price_cents, numericality: {
    only_integer: true,
    greater_than_or_equal_to: MIN_PRICE_CENTS,
    less_than_or_equal_to: MAX_PRICE_CENTS
  }, allow_nil: true
  validates :price_cents, presence: true, unless: :draft?
  validates :retail_price_cents, numericality: {
    only_integer: true,
    greater_than_or_equal_to: MIN_PRICE_CENTS,
    less_than_or_equal_to: MAX_RETAIL_PRICE_CENTS
  }, allow_nil: true
  validate :retail_price_above_asking
  validates :shipping_cents, :shipping_us_cents, :shipping_ca_cents, numericality: {
    only_integer: true,
    greater_than_or_equal_to: 0,
    less_than_or_equal_to: MAX_SHIPPING_CENTS
  }
  validates :currency, presence: true

  before_validation :assign_slug
  before_validation :normalize_demo_video_url
  before_validation :apply_free_shipping
  before_validation :sync_shipping_columns
  before_save :assign_demo_video_title, if: :will_save_change_to_demo_video_url?
  before_save :stamp_published_at
  before_save :clear_featured_when_sold

  SORTS = {
    "latest" => "Latest",
    "views_desc" => "Most viewed"
  }.freeze

  scope :active, -> { where(status: "active") }
  scope :pending, -> { where(status: "pending") }
  scope :sold, -> { where(status: "sold") }
  scope :profile_visible, -> { where(status: %w[active sold]) }
  # Live recency: when it went on the floor, not when the draft row was created.
  scope :newest, -> { order(Arel.sql(NEWEST_ORDER_SQL), id: :desc) }

  # Paid sales, newest first. Sold cards stay non-linkable on public pages.
  def self.recently_sold(limit: 8)
    listing_ids = Order.paid
      .where.not(paid_at: nil)
      .order(paid_at: :desc)
      .limit(limit * 3)
      .pluck(:listing_id)
      .uniq
      .first(limit)

    return none if listing_ids.empty?

    records = sold.where(id: listing_ids).includes(:user).index_by(&:id)
    listing_ids.filter_map { |id| records[id] }
  end
  scope :price_high_to_low, -> { order(price_cents: :desc, created_at: :desc) }
  scope :price_low_to_high, -> { order(price_cents: :asc, created_at: :desc) }
  scope :most_viewed, -> { order(views_count: :desc).order(Arel.sql(NEWEST_ORDER_SQL), id: :desc) }
  scope :featured_first, -> { order(featured: :desc) }

  def self.sorted_by(key)
    featured_first.merge(
      case key.to_s
      when "views_desc" then most_viewed
      else newest
      end
    )
  end

  def self.in_category(key)
    return all unless CATEGORIES.key?(key.to_s)

    where(category: key)
  end

  def self.category_options
    CATEGORIES.map { |value, label| [ label, value ] }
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
          OR LOWER(COALESCE(listings.created_by, '')) LIKE :term
          OR LOWER(COALESCE(listings.description, '')) LIKE :term
          OR LOWER(COALESCE(users.first_name, '')) LIKE :term
          OR LOWER(COALESCE(users.last_name, '')) LIKE :term
          OR LOWER(COALESCE(users.name, '')) LIKE :term
          OR LOWER(COALESCE(users.public_name, '')) LIKE :term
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

  def retail_price_dollars
    return if retail_price_cents.nil?

    retail_price_cents / 100.0
  end

  def retail_price_dollars=(value)
    if value.blank?
      self.retail_price_cents = nil
      return
    end

    self.retail_price_cents = (BigDecimal(value.to_s) * 100).round
  rescue ArgumentError, TypeError
    self.retail_price_cents = nil
  end

  def savings_cents
    return if retail_price_cents.blank? || price_cents.blank?

    amount = retail_price_cents - price_cents
    amount if amount.positive?
  end

  def savings_dollars
    return if savings_cents.blank?

    savings_cents / 100.0
  end

  def compares_to_retail?
    savings_cents.present?
  end

  def self.reserved_slug?(value)
    RESERVED_SLUGS.include?(normalize_slug(value))
  end

  def self.normalize_slug(value)
    value.to_s.parameterize.gsub(/[^a-z0-9]+/, "-").gsub(/\A-+|-+\z/, "").slice(0, SLUG_MAX)
  end

  def self.unique_slug_from(source, exclude_id: nil)
    base = normalize_slug(source)
    base = "listing" if base.blank? || reserved_slug?(base) || base.match?(/\A\d+\z/)
    candidate = base
    n = 2
    scope = exclude_id ? where.not(id: exclude_id) : all
    while reserved_slug?(candidate) || candidate.match?(/\A\d+\z/) || scope.exists?(slug: candidate)
      suffix = "-#{n}"
      candidate = "#{base.slice(0, SLUG_MAX - suffix.length)}#{suffix}"
      n += 1
    end
    candidate
  end

  def self.from_param!(value)
    raw = value.to_s
    if raw.match?(/\A\d+\z/)
      find_by(id: raw) || find_by!(slug: raw)
    else
      find_by!(slug: raw.downcase)
    end
  end

  def to_param
    slug.presence || id.to_s
  end

  def self.normalize_ship_to(code)
    code.to_s.upcase == "CA" ? "CA" : "US"
  end

  def self.ship_to_label(code)
    normalize_ship_to(code) == "CA" ? "Canada" : "United States"
  end

  def shipping_dollars
    shipping_cents.to_i / 100.0
  end

  def shipping_us_dollars
    shipping_us_cents.to_i / 100.0
  end

  def shipping_ca_dollars
    shipping_ca_cents.to_i / 100.0
  end

  def shipping_us_dollars=(value)
    self.shipping_us_cents = dollars_to_cents(value)
  end

  def shipping_ca_dollars=(value)
    self.shipping_ca_cents = dollars_to_cents(value)
  end

  def shipping_cents_for(country)
    normalize_ship_to(country) == "CA" ? shipping_ca_cents.to_i : shipping_us_cents.to_i
  end

  def shipping_dollars_for(country)
    shipping_cents_for(country) / 100.0
  end

  def total_cents_for(country)
    price_cents.to_i + shipping_cents_for(country)
  end

  def total_dollars_for(country)
    total_cents_for(country) / 100.0
  end

  def shipping_fees_differ?
    shipping_us_cents.to_i != shipping_ca_cents.to_i
  end

  def offer_min_dollars
    return if offer_min_cents.blank?

    offer_min_cents / 100.0
  end

  def offer_min_dollars=(value)
    if value.blank?
      self.offer_min_cents = nil
      return
    end

    self.offer_min_cents = (BigDecimal(value.to_s) * 100).round
  rescue ArgumentError, TypeError
    self.offer_min_cents = nil
  end

  def offer_floor_cents
    [ offer_min_cents, MIN_PRICE_CENTS ].compact.max
  end

  def accepts_offers?
    offers_enabled? && active?
  end

  def shipping_dollars=(value)
    cents = dollars_to_cents(value)
    self.shipping_us_cents = cents
    self.shipping_ca_cents = cents
    self.shipping_cents = cents
  end

  def charged_shipping?
    !free_shipping? && (shipping_us_cents.to_i.positive? || shipping_ca_cents.to_i.positive?)
  end

  def total_cents
    price_cents.to_i + [ shipping_us_cents.to_i, shipping_ca_cents.to_i ].max
  end

  def total_dollars
    total_cents / 100.0
  end

  def display_title
    return title if created_by.blank?

    "#{title} by #{created_by}"
  end

  def seo_title
    "#{display_title} — MagicShire"
  end

  def seo_description
    facts = [
      condition_label.presence,
      (price_cents ? "$#{format("%.2f", price_dollars)}" : nil),
      "used magic"
    ].compact.join(" · ")
    body = description.to_s.squish
    text = body.present? ? "#{body} #{facts}" : "#{title} — #{facts}. Buy on MagicShire."
    text.squish.truncate(160)
  end

  def condition_label
    CONDITIONS[condition] || condition.to_s.humanize
  end

  def instructions_label
    INSTRUCTIONS.fetch(includes_instructions?)
  end

  def self.condition_options
    CONDITIONS.map { |key, label| [ "#{label} — #{CONDITION_HINTS[key]}", key ] }
  end

  def self.instructions_options
    INSTRUCTIONS.map { |value, label| [ label, value ] }
  end

  def draft?
    status == "draft"
  end

  def pending?
    status == "pending"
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

  def feature!
    raise ActiveRecord::RecordNotSaved, "Listing must be saved before it can be featured" unless persisted?
    raise "Sold listings can’t be featured" if sold?

    now = Time.current
    transaction do
      self.class.where(featured: true).update_all(featured: false, updated_at: now)
      self.class.where(id: id).update_all(featured: true, updated_at: now)
    end
    reload
    self
  end

  def unfeature!
    update_columns(featured: false, updated_at: Time.current)
    self
  end

  def mark_rare!
    raise ActiveRecord::RecordNotSaved, "Listing must be saved before it can be marked rare" unless persisted?

    update_columns(rare: true, updated_at: Time.current)
    self
  end

  def unmark_rare!
    update_columns(rare: false, updated_at: Time.current)
    self
  end

  def approve!(category: nil)
    raise "Only pending listings can be approved" unless pending?

    assigned = category.to_s.presence || self.category
    raise "Pick a category before approving" unless CATEGORIES.key?(assigned.to_s)

    update!(status: "active", category: assigned)
    clear_pending_approval_alerts!
  end

  def category_label
    CATEGORIES[category]
  end

  def reject!(reason: nil)
    raise "Only pending listings can be rejected" unless pending?

    note = reason.to_s.strip.presence
    move_to_draft!
    notify_returned_to_draft!(
      title: "Not approved: “#{self.title}”",
      body: note || "An admin returned this listing to draft. Edit and publish again when ready."
    )
    email_seller_listing_rejected!(note)
  end

  def returnable_to_draft?
    persisted? && !draft? && !sold? && !purchased?
  end

  def return_to_draft!(reason: nil)
    raise "Listing is already a draft" if draft?
    raise "Sold listings can’t be returned to draft" if sold? || purchased?

    note = reason.to_s.strip.presence
    move_to_draft!
    notify_returned_to_draft!(
      title: "Returned to draft: “#{title}”",
      body: note || "An admin returned this listing to draft. Edit and publish again when ready."
    )
    email_seller_listing_returned_to_draft!(note)
  end

  def clear_pending_approval_alerts!
    Notification.where(kind: "listing_pending", notifiable: self).delete_all
  end
  private :clear_pending_approval_alerts!

  def move_to_draft!
    transaction do
      update!(status: "draft", featured: false)
      offers.open.find_each(&:cancel_for_sale!)
    end
    clear_pending_approval_alerts!
  end
  private :move_to_draft!

  def notify_returned_to_draft!(title:, body:)
    Notification.notify!(
      user: user,
      kind: "system",
      title: title,
      body: body,
      url: Rails.application.routes.url_helpers.edit_listing_path(self),
      notifiable: self
    )
  end
  private :notify_returned_to_draft!

  def email_seller_listing_rejected!(reason)
    return if user.blank? || user.deleted?
    return if user.email_address.blank?

    ListingMailer.rejected(self, reason: reason).deliver_now
  rescue StandardError => e
    Rails.logger.error("[mail] listing rejected email failed listing=#{id} to=#{user.email_address}: #{e.class}: #{e.message}")
  end
  private :email_seller_listing_rejected!

  def email_seller_listing_returned_to_draft!(reason)
    return if user.blank? || user.deleted?
    return if user.email_address.blank?

    ListingMailer.returned_to_draft(self, reason: reason).deliver_now
  rescue StandardError => e
    Rails.logger.error("[mail] listing returned to draft email failed listing=#{id} to=#{user.email_address}: #{e.class}: #{e.message}")
  end
  private :email_seller_listing_returned_to_draft!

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

  def demo_video_href
    Listings::DemoVideo.href(demo_video_url)
  end

  def demo_video_display_title
    demo_video_title.presence || Listings::DemoVideo.title_for(demo_video_url) || "Video"
  end

  def relistable?
    sold? && !orders.where(status: "paid").exists? && publishable?
  end

  def relist!
    raise "Listing cannot be relisted" unless relistable?

    update!(status: "active")
  end

  def removable?
    !purchased? && !removed?
  end

  # Public browse, search, messaging, and view counts — for-sale listings only.
  def publicly_visible?
    active?
  end

  # Public product page. Sold listings stay readable; removed stay hidden.
  def publicly_viewable?
    active? || sold?
  end

  def record_view!(viewer:, visitor_key:)
    return false if visitor_key.blank?
    return false if owned_by?(viewer)
    return false unless publicly_visible?

    listing_views.create!(visitor_key: visitor_key.to_s)
    increment!(:views_count)
    true
  rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique
    false
  end

  def soft_remove!
    raise "Listing cannot be removed" unless removable?

    update_column(:status, "removed")
  end

  private

  def clear_featured_when_sold
    self.featured = false if sold?
  end

  def stamp_published_at
    return unless will_save_change_to_status?
    return unless status == "active"

    self.published_at = Time.current
  end

  def assign_slug
    return if slug.present?
    return if title.blank?

    self.slug = self.class.unique_slug_from(title, exclude_id: id)
  end

  def normalize_demo_video_url
    self.demo_video_url = Listings::DemoVideo.normalize(demo_video_url)
  end

  def demo_video_url_must_be_http
    return if demo_video_url.blank?
    return if demo_video_href.present?

    errors.add(:demo_video_url, "must be a valid http or https link")
  end

  def assign_demo_video_title
    self.demo_video_title = demo_video_url.present? ? Listings::DemoVideo.title_for(demo_video_url) : nil
  end

  def slug_not_reserved
    return if slug.blank?
    return unless self.class.reserved_slug?(slug)

    errors.add(:slug, "is reserved")
  end

  def apply_free_shipping
    return unless free_shipping?

    self.shipping_dollars = 0
  end

  def dollars_to_cents(value)
    return 0 if value.blank?

    (BigDecimal(value.to_s) * 100).round
  rescue ArgumentError, TypeError
    0
  end

  def retail_price_above_asking
    return if retail_price_cents.blank? || price_cents.blank?
    return if retail_price_cents > price_cents

    errors.add(:retail_price_dollars, "must be higher than the asking price")
  end

  def sync_shipping_columns
    if will_save_change_to_shipping_cents? &&
        !will_save_change_to_shipping_us_cents? &&
        !will_save_change_to_shipping_ca_cents?
      self.shipping_us_cents = shipping_cents
      self.shipping_ca_cents = shipping_cents
    else
      self.shipping_cents = [ shipping_us_cents.to_i, shipping_ca_cents.to_i ].max
    end
  end

  def normalize_ship_to(code)
    self.class.normalize_ship_to(code)
  end
end
