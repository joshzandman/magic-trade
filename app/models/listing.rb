class Listing < ApplicationRecord
  belongs_to :user
  has_many :orders, dependent: :restrict_with_exception
  has_many :wishlist_items, dependent: :destroy
  has_many :conversations, dependent: :destroy
  has_many_attached :photos

  CONDITIONS = {
    "like_new" => "Like new",
    "good" => "Good",
    "poor" => "Poor"
  }.freeze

  STATUSES = %w[draft active sold removed].freeze

  MIN_PRICE_CENTS = 500
  MAX_PRICE_CENTS = 500_000
  MAX_PHOTOS = 3

  validates :title, presence: true, length: { maximum: 120 }
  validates :description, length: { maximum: 5_000 }, allow_blank: true
  validates :condition, inclusion: { in: CONDITIONS.keys }
  validates :status, inclusion: { in: STATUSES }
  validates :price_cents, numericality: {
    only_integer: true,
    greater_than_or_equal_to: MIN_PRICE_CENTS,
    less_than_or_equal_to: MAX_PRICE_CENTS
  }
  validates :currency, presence: true
  validate :photo_count_limits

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

  after_save :track_published_transition
  after_save :sync_photos_order!
  after_commit :notify_on_published, on: [ :create, :update ]

  def self.sorted_by(key)
    case key.to_s
    when "price_desc" then price_high_to_low
    when "price_asc" then price_low_to_high
    else newest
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
    price_cents / 100.0
  end

  def price_dollars=(value)
    self.price_cents = (BigDecimal(value.to_s) * 100).round
  rescue ArgumentError, TypeError
    self.price_cents = nil
  end

  def condition_label
    CONDITIONS[condition] || condition.to_s.humanize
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

  def ordered_photo_attachments
    attachments = photos.attachments.to_a
    return attachments if photos_order.blank?

    order = Array(photos_order).map(&:to_i)
    attachments.sort_by { |attachment| order.index(attachment.id) || 1_000 }
  end

  def ordered_photos
    ordered_photo_attachments.map(&:blob)
  end

  def cover_photo
    ordered_photo_attachments.first
  end

  def photo_slots_remaining
    [ MAX_PHOTOS - photos.attachments.size, 0 ].max
  end

  def apply_photo_order!(ordered_ids)
    ids = Array(ordered_ids).map(&:to_i)
    existing = photos.attachments.pluck(:id)
    cleaned = ids.select { |id| existing.include?(id) }
    cleaned.concat(existing - cleaned)
    update_column(:photos_order, cleaned)
  end

  def remove_photos_by_ids!(ids)
    ids = Array(ids).map(&:to_i).reject(&:zero?)
    return if ids.empty?

    remaining = photos.attachments.where.not(id: ids).count
    if remaining < 1
      errors.add(:photos, "must keep at least one photo")
      return false
    end

    photos.attachments.where(id: ids).find_each(&:purge)
    if photos_order.present?
      update_column(:photos_order, Array(photos_order).map(&:to_i) - ids)
    end
    true
  end

  private

  def photo_count_limits
    count = photos.attachments.size
    errors.add(:photos, "must include at least one photo") if count < 1
    errors.add(:photos, "can have at most #{MAX_PHOTOS} photos") if count > MAX_PHOTOS
  end

  def sync_photos_order!
    return unless photos.attached?

    existing_ids = photos.attachments.pluck(:id)
    order = Array(photos_order).map(&:to_i) & existing_ids
    missing = existing_ids - order
    new_order = order + missing
    return if new_order == Array(photos_order).map(&:to_i)

    update_column(:photos_order, new_order)
  end

  def track_published_transition
    @just_published = saved_change_to_status? &&
                      status == "active" &&
                      status_before_last_save != "active"
  end

  def notify_on_published
    return unless @just_published

    path = Rails.application.routes.url_helpers.listing_path(self)
    body = "$#{format("%.2f", price_dollars)} · #{condition_label}"
    notice_title = "#{user.display_name} listed “#{self.title}”"

    notified_ids = Set.new

    user.followers.find_each do |follower|
      Notification.notify!(
        user: follower,
        actor: user,
        kind: "new_listing",
        title: notice_title,
        body: body,
        url: path,
        notifiable: self
      )
      notified_ids << follower.id
    end

    notify_admins_in_app!(title: notice_title, body: body, url: path, skip_user_ids: notified_ids)
  ensure
    @just_published = false
  end

  def notify_admins_in_app!(title:, body:, url:, skip_user_ids: [])
    admin_email = AppConfig.admin_notify_email.to_s.strip.downcase

    recipients = User.where(role: "admin")
    if admin_email.present?
      recipients = recipients.or(User.where(email_address: admin_email))
    end

    recipients.find_each do |admin|
      next if admin.id == user_id
      next if skip_user_ids.include?(admin.id)

      Notification.notify!(
        user: admin,
        actor: user,
        kind: "new_listing",
        title: title,
        body: body,
        url: url,
        notifiable: self
      )
    end
  end
end
