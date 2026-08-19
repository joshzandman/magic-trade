class Order < ApplicationRecord
  include ShippingAddress

  belongs_to :listing
  belongs_to :buyer, class_name: "User"
  belongs_to :seller, class_name: "User"
  belongs_to :offer, optional: true
  has_one :rating, dependent: :destroy

  STATUSES = %w[open paid cancelled disputed refunded].freeze
  PAYPAL_RETURN_PURPOSE = :paypal_return
  PAYPAL_RETURN_EXPIRES_IN = 2.hours
  REVIEW_REQUEST_WAIT = 4.days

  validates :amount_cents, numericality: { only_integer: true, greater_than: 0 }
  validates :shipping_cents, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :ship_to_country, inclusion: { in: Listing::SHIP_TO_COUNTRIES }, allow_blank: true
  validates :status, inclusion: { in: STATUSES }
  validates :currency, presence: true
  validates :tracking_number, length: { maximum: 80 }, allow_blank: true
  validate :require_shipping_address, on: :create

  scope :newest, -> { order(created_at: :desc) }
  scope :paid, -> { where(status: "paid") }
  scope :refunded, -> { where(status: "refunded") }
  scope :open_orders, -> { where(status: "open") }
  # Purchases / Sold: finished payments, including later refunds.
  scope :recorded, -> { where(status: %w[paid refunded]) }
  scope :review_requestable, -> {
    requested_listing_ids = where.not(review_requested_at: nil).select(:listing_id)

    paid
      .where.missing(:rating)
      .where("orders.paid_at <= ?", REVIEW_REQUEST_WAIT.ago)
      .where(review_requested_at: nil)
      .where.not(listing_id: requested_listing_ids)
      .joins(:buyer)
      .merge(User.not_banned.not_deleted)
  }

  def paid?
    status == "paid"
  end

  def open?
    status == "open"
  end

  def refunded?
    status == "refunded"
  end

  def shipped?
    shipped_at.present?
  end

  def amount_dollars
    amount_cents / 100.0
  end

  def shipping_dollars
    shipping_cents.to_i / 100.0
  end

  def item_cents
    amount_cents - shipping_cents.to_i
  end

  def item_dollars
    item_cents / 100.0
  end

  def charged_shipping?
    shipping_cents.to_i.positive?
  end

  def ship_to_label
    Listing.ship_to_label(ship_to_country)
  end

  def rateable_by?(user)
    paid? && user.present? && buyer_id == user.id && rating.blank?
  end

  def review_requestable?
    return false unless paid?
    return false if rating.present?
    return false if buyer.blank? || buyer.inactive?
    return false unless sold_long_enough_for_review_request?
    return false if review_already_requested_for_listing?

    true
  end

  def review_already_requested_for_listing?
    return true if review_requested_at.present?

    self.class.where(listing_id: listing_id).where.not(review_requested_at: nil).exists?
  end

  def sold_long_enough_for_review_request?
    paid_at.present? && paid_at <= REVIEW_REQUEST_WAIT.ago
  end

  def self.total_paid_cents
    paid.sum(:amount_cents)
  end

  def self.total_paid_dollars
    total_paid_cents / 100.0
  end

  # Short-lived token on PayPal return/cancel URLs so we can restore the buyer
  # if the browser drops the session cookie on the cross-site hop back.
  def paypal_return_token
    signed_id(purpose: PAYPAL_RETURN_PURPOSE, expires_in: PAYPAL_RETURN_EXPIRES_IN)
  end

  def self.find_by_paypal_return_token(token)
    return if token.blank?

    find_signed(token.to_s, purpose: PAYPAL_RETURN_PURPOSE)
  rescue ActiveSupport::MessageVerifier::InvalidSignature
    nil
  end

  private

  def require_shipping_address
    validate_shipping_address(required: true)
  end
end
