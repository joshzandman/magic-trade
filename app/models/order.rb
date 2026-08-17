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
