class Rating < ApplicationRecord
  belongs_to :order
  belongs_to :listing
  belongs_to :buyer, class_name: "User"
  belongs_to :seller, class_name: "User"

  SCORES = (1..5).to_a.freeze

  validates :score, presence: true, inclusion: { in: SCORES }
  validates :order_id, uniqueness: true
  validate :buyer_must_own_paid_order
  validate :seller_must_match_order

  scope :for_seller, ->(user) { where(seller_id: user.id) }

  def self.average_for(seller)
    avg = for_seller(seller).average(:score)
    avg&.to_f&.round(1)
  end

  def self.count_for(seller)
    for_seller(seller).count
  end

  private

  def buyer_must_own_paid_order
    return if order.blank? || buyer.blank?

    unless order.paid?
      errors.add(:order, "must be paid before rating")
      return
    end

    errors.add(:buyer, "must be the buyer on this order") if order.buyer_id != buyer_id
  end

  def seller_must_match_order
    return if order.blank? || seller.blank?

    errors.add(:seller, "must be the seller on this order") if order.seller_id != seller_id
  end
end
