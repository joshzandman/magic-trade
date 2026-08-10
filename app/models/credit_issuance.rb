class CreditIssuance < ApplicationRecord
  belongs_to :order
  belongs_to :user

  STATUSES = %w[pending issued failed].freeze

  validates :amount_cents, numericality: { only_integer: true, greater_than: 0 }
  validates :status, inclusion: { in: STATUSES }
  validates :order_id, uniqueness: true

  def issued?
    status == "issued"
  end

  def amount_dollars
    amount_cents / 100.0
  end
end
