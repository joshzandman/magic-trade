class Offer < ApplicationRecord
  STATUSES = %w[pending accepted declined withdrawn cancelled].freeze
  PARTIES = %w[buyer seller].freeze

  belongs_to :listing
  belongs_to :buyer, class_name: "User"
  belongs_to :seller, class_name: "User"
  has_one :order, dependent: :nullify

  validates :amount_cents, numericality: { only_integer: true, greater_than: 0 }
  validates :status, inclusion: { in: STATUSES }
  validates :last_offered_by, inclusion: { in: PARTIES }
  validate :amount_within_bounds, on: :create
  validate :buyer_is_not_seller
  validate :one_open_offer_per_buyer, on: :create

  scope :pending, -> { where(status: "pending") }
  scope :open, -> { where(status: "pending") }
  scope :for_user, ->(user) { where("buyer_id = :id OR seller_id = :id", id: user.id) }
  scope :incoming_for, ->(user) { pending.where(seller_id: user.id, last_offered_by: "buyer") }
  scope :recent_first, -> { order(updated_at: :desc) }

  def self.open_for(listing:, buyer:)
    pending.find_by(listing: listing, buyer: buyer)
  end

  def pending?
    status == "pending"
  end

  def accepted?
    status == "accepted"
  end

  def amount_dollars
    amount_cents / 100.0
  end

  def amount_dollars=(value)
    self.amount_cents = (BigDecimal(value.to_s) * 100).round
  rescue ArgumentError, TypeError
    self.amount_cents = nil
  end

  def total_cents(ship_to = nil)
    amount_cents + listing.shipping_cents_for(ship_to)
  end

  def total_dollars(ship_to = nil)
    total_cents(ship_to) / 100.0
  end

  def participant?(user)
    user.present? && (user.id == buyer_id || user.id == seller_id)
  end

  def awaiting?(user)
    return false unless pending?
    return false if user.blank?

    if last_offered_by == "buyer"
      user.id == seller_id
    else
      user.id == buyer_id
    end
  end

  def accept!(user)
    raise ArgumentError, "Not your turn" unless awaiting?(user)
    raise ArgumentError, "Listing is no longer available" unless listing.active?

    update!(status: "accepted", accepted_at: Time.current, responded_at: Time.current)
    notify_other!(user, kind: "offer_accepted", title: "Offer accepted: “#{listing.title}”",
                  body: "Pay $#{format("%.2f", amount_dollars)}#{listing.charged_shipping? ? " plus shipping" : ""} to complete the purchase.")
  end

  def decline!(user)
    raise ArgumentError, "Not your turn" unless awaiting?(user)

    update!(status: "declined", responded_at: Time.current)
    notify_other!(user, kind: "offer_declined", title: "Offer declined: “#{listing.title}”",
                  body: "The #{user.id == seller_id ? "seller" : "buyer"} declined $#{format("%.2f", amount_dollars)}.")
  end

  def withdraw!(user)
    raise ArgumentError, "Only the buyer can withdraw" unless user&.id == buyer_id
    raise ArgumentError, "Offer is not open" unless pending?

    update!(status: "withdrawn", responded_at: Time.current)
    notify_other!(user, kind: "offer_declined", title: "Offer withdrawn: “#{listing.title}”",
                  body: "#{buyer.display_name} withdrew their offer.")
  end

  def counter!(user, new_amount_dollars)
    raise ArgumentError, "Not your turn" unless awaiting?(user)

    cents = (BigDecimal(new_amount_dollars.to_s) * 100).round
    raise ArgumentError, "Enter a valid amount" if cents <= 0

    if user.id == buyer_id && listing.offer_floor_cents.present? && cents < listing.offer_floor_cents
      raise ArgumentError, "Offer must be at least $#{format("%.2f", listing.offer_floor_cents / 100.0)}"
    end
    if listing.price_cents.present? && cents > listing.price_cents
      raise ArgumentError, "Offer can’t be more than the listing price"
    end
    if cents < Listing::MIN_PRICE_CENTS
      raise ArgumentError, "Offer is too low"
    end

    party = user.id == seller_id ? "seller" : "buyer"
    update!(
      amount_cents: cents,
      last_offered_by: party,
      responded_at: Time.current
    )
    notify_other!(
      user,
      kind: "offer_countered",
      title: "Counteroffer: “#{listing.title}”",
      body: "#{user.display_name} offered $#{format("%.2f", amount_dollars)}."
    )
  end

  def cancel_for_sale!
    return unless pending?

    update_columns(status: "cancelled", responded_at: Time.current, updated_at: Time.current)
  end

  private

  def amount_within_bounds
    return if amount_cents.blank? || listing.blank?

    if amount_cents < Listing::MIN_PRICE_CENTS
      errors.add(:amount_dollars, "is too low")
    end
    if listing.price_cents.present? && amount_cents > listing.price_cents
      errors.add(:amount_dollars, "can’t be more than the listing price")
    end
    if last_offered_by == "buyer" && listing.offer_floor_cents.present? && amount_cents < listing.offer_floor_cents
      errors.add(:amount_dollars, "must be at least $#{format("%.2f", listing.offer_floor_cents / 100.0)}")
    end
  end

  def buyer_is_not_seller
    return if buyer_id.blank? || seller_id.blank?
    return if buyer_id != seller_id

    errors.add(:buyer, "can’t offer on your own listing")
  end

  def one_open_offer_per_buyer
    return if listing_id.blank? || buyer_id.blank?
    return unless self.class.pending.exists?(listing_id: listing_id, buyer_id: buyer_id)

    errors.add(:base, "You already have an open offer on this listing")
  end

  def notify_other!(actor, kind:, title:, body:)
    recipient = actor.id == buyer_id ? seller : buyer
    Notification.notify!(
      user: recipient,
      actor: actor,
      kind: kind,
      title: title,
      body: body,
      url: Rails.application.routes.url_helpers.offer_path(self),
      notifiable: self
    )
  end
end
