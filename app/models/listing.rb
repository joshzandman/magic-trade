class Listing < ApplicationRecord
  belongs_to :user
  has_many :orders, dependent: :restrict_with_exception
  has_many :wishlist_items, dependent: :destroy
  has_many_attached :photos

  CONDITIONS = {
    "like_new" => "Like new",
    "good" => "Good",
    "fair" => "Fair",
    "poor" => "Poor"
  }.freeze

  STATUSES = %w[draft active reserved sold removed].freeze

  MIN_PRICE_CENTS = 500
  MAX_PRICE_CENTS = 500_000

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

  scope :active, -> { where(status: "active") }
  scope :newest, -> { order(created_at: :desc) }

  after_commit :notify_followers_if_published, on: [ :create, :update ]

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

  def owned_by?(user)
    user.present? && user_id == user.id
  end

  def publishable?
    user.can_sell? && title.present? && price_cents.present?
  end

  private

  def notify_followers_if_published
    return unless active?
    status_change = previous_changes["status"]
    return unless status_change
    return if status_change.last != "active"
    return if status_change.first == "active"

    user.followers.find_each do |follower|
      Notification.notify!(
        user: follower,
        actor: user,
        kind: "new_listing",
        title: "#{user.display_name} listed “#{title}”",
        body: "$#{format("%.2f", price_dollars)} · #{condition_label}",
        url: Rails.application.routes.url_helpers.listing_path(self),
        notifiable: self
      )
    end
  end
end

