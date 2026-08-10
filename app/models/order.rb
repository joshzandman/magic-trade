class Order < ApplicationRecord
  belongs_to :listing
  belongs_to :buyer, class_name: "User"
  belongs_to :seller, class_name: "User"

  STATUSES = %w[pending_payment paid cancelled disputed].freeze

  validates :amount_cents, numericality: { only_integer: true, greater_than: 0 }
  validates :status, inclusion: { in: STATUSES }
  validates :currency, presence: true

  scope :newest, -> { order(created_at: :desc) }

  def paid?
    status == "paid"
  end

  def amount_dollars
    amount_cents / 100.0
  end
end
