class Notification < ApplicationRecord
  belongs_to :user
  belongs_to :actor, class_name: "User", optional: true
  belongs_to :notifiable, polymorphic: true, optional: true

  KINDS = %w[new_follower new_listing order_paid new_message listing_flagged system].freeze

  validates :kind, inclusion: { in: KINDS }
  validates :title, presence: true

  scope :unread, -> { where(read_at: nil) }
  scope :newest, -> { order(created_at: :desc) }

  after_create_commit :broadcast_create

  def self.notify!(user:, title:, kind: "system", actor: nil, body: nil, url: nil, notifiable: nil)
    create!(
      user: user,
      actor: actor,
      kind: kind,
      title: title,
      body: body,
      url: url,
      notifiable: notifiable
    )
  end

  def read?
    read_at.present?
  end

  def mark_read!
    update!(read_at: Time.current) if read_at.nil?
  end

  private

  def broadcast_create
    # Sync broadcasts so toasts/badge update immediately in dev (same process as Cable).
    broadcast_prepend_to(
      [ user, :notifications ],
      target: "notifications_list",
      partial: "notifications/item",
      locals: { notification: self }
    )
    broadcast_replace_to(
      [ user, :notifications ],
      target: "notifications_badge",
      partial: "notifications/badge",
      locals: { count: user.unread_notifications_count }
    )
    broadcast_prepend_to(
      [ user, :notifications ],
      target: "notification_toasts",
      partial: "notifications/toast",
      locals: { notification: self }
    )
  end
end
