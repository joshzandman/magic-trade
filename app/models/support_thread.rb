class SupportThread < ApplicationRecord
  STATUSES = %w[open done].freeze

  belongs_to :user
  belongs_to :resolved_by, class_name: "User", optional: true
  has_many :support_messages, dependent: :destroy

  validates :user_id, uniqueness: true
  validates :status, inclusion: { in: STATUSES }
  validate :user_is_not_admin, on: :create

  scope :open, -> { where(status: "open") }
  scope :done, -> { where(status: "done") }
  scope :with_messages, -> { where.not(last_message_at: nil) }
  scope :recent_first, -> {
    order(Arel.sql("CASE WHEN last_message_at IS NULL THEN 1 ELSE 0 END, last_message_at DESC, updated_at DESC"))
  }

  def self.find_or_create_for!(user)
    raise ArgumentError, "user required" if user.blank?
    raise ArgumentError, "admins use the support inbox" if user.admin?

    find_or_create_by!(user: user)
  end

  def open?
    status == "open"
  end

  def done?
    status == "done"
  end

  def messaging_blocked?
    user&.inactive?
  end

  def status_label
    done? ? "Closed" : status.to_s.humanize
  end

  def reopen!
    return if open?

    update!(status: "open", resolved_at: nil, resolved_by: nil)
    broadcast_status
  end

  def resolve!(admin)
    raise ArgumentError, "admin required" unless admin&.admin?

    update!(status: "done", resolved_at: Time.current, resolved_by: admin)
    notify_user_closed
    broadcast_status
  end

  def unread_for_user?
    unread_count_for_user.positive?
  end

  def unread_for_admins?
    unread_count_for_admins.positive?
  end

  def unread_count_for_user
    scope = support_messages.where.not(user_id: user_id)
    scope = scope.where("created_at > ?", user_last_read_at) if user_last_read_at.present?
    scope.count
  end

  def unread_count_for_admins
    scope = support_messages.where(user_id: user_id)
    scope = scope.where("created_at > ?", admin_last_read_at) if admin_last_read_at.present?
    scope.count
  end

  def mark_read_for_user!
    update_column(:user_last_read_at, Time.current)
    clear_alerts_for!(user)
    broadcast_user_badge
    broadcast_receipt_for(latest_staff_message)
  end

  def mark_read_for_admins!
    update_column(:admin_last_read_at, Time.current)
    User.admin_recipients.find_each { |admin| clear_alerts_for!(admin) }
    broadcast_receipt_for(latest_customer_message)
  end

  def clear_alerts_for!(reader)
    return if reader.blank?

    message_ids = support_messages.limit(500).pluck(:id)
    ids = []
    if message_ids.any?
      ids.concat(
        reader.notifications.where(
          kind: "support_message",
          notifiable_type: "SupportMessage",
          notifiable_id: message_ids
        ).pluck(:id)
      )
    end
    ids.concat(reader.notifications.where(kind: "system", notifiable: self).pluck(:id))
    ids.uniq!
    return if ids.empty?

    Notification.where(id: ids).delete_all
    broadcast_support_alerts_removed(reader, ids)
  end

  def last_message
    if support_messages.loaded?
      support_messages.max_by(&:created_at)
    else
      support_messages.order(created_at: :desc).first
    end
  end

  def latest_customer_message
    support_messages.where(user_id: user_id).order(created_at: :desc, id: :desc).first
  end

  def latest_customer_message_id
    support_messages.where(user_id: user_id).order(created_at: :desc, id: :desc).limit(1).pick(:id)
  end

  def latest_staff_message
    staff_messages.order(created_at: :desc, id: :desc).first
  end

  def latest_staff_message_id
    staff_messages.order(created_at: :desc, id: :desc).limit(1).pick(:id)
  end

  def staff_messages
    support_messages.where.not(user_id: user_id)
  end

  def recent_messages(limit = 50)
    support_messages.includes(:user).order(created_at: :desc).limit(limit).to_a.reverse
  end

  def touch_last_message!
    update_column(:last_message_at, Time.current)
  end

  def preview
    last_message&.preview
  end

  def first_staff_responder
    staff_message = if support_messages.loaded?
      support_messages.select(&:from_staff?).min_by { |msg| [ msg.created_at, msg.id ] }
    else
      support_messages.joins(:user).where(users: { role: "admin" }).order(:created_at, :id).first
    end
    staff_message&.user
  end

  def member_subtitle
    return "Send us a message" if done? || first_staff_responder.blank?

    "Support has joined the chat"
  end

  private

  def user_is_not_admin
    return if user.blank? || !user.admin?

    errors.add(:user, "admins use the support inbox")
  end

  def notify_user_closed
    Notification.notify!(
      user: user,
      actor: resolved_by,
      kind: "system",
      title: "Support closed your chat",
      body: "Reply to open it back up.",
      url: Rails.application.routes.url_helpers.support_path,
      notifiable: self
    )
  end

  def broadcast_receipt_for(message)
    return if message.blank?

    message.association(:support_thread).target = self
    [
      [ self, user ],
      [ self, :staff ]
    ].each do |stream|
      broadcast_replace_to(
        stream,
        target: ActionView::RecordIdentifier.dom_id(message, :receipt),
        partial: "shared/chat_receipt",
        locals: { message: message }
      )
    end
  end

  def broadcast_user_badge
    broadcast_replace_to(
      [ user, :support ],
      target: "support_unread_badge",
      partial: "support/unread_badge",
      locals: { count: 0 }
    )
  end

  def broadcast_support_alerts_removed(reader, ids)
    ids.each do |id|
      broadcast_remove_to([ reader, :notifications ], target: ActionView::RecordIdentifier.dom_id(Notification.new(id: id)))
      broadcast_remove_to([ reader, :notifications ], target: "toast_#{id}")
    end
    broadcast_replace_to(
      [ reader, :notifications ],
      target: "notifications_badge",
      partial: "notifications/badge",
      locals: { count: reader.unread_notifications_count }
    )
  end

  def broadcast_status
    broadcast_replace_to(
      self,
      target: "support_thread_status",
      partial: "support/status_badge",
      locals: { thread: self }
    )
    broadcast_replace_to(
      self,
      target: "support_thread_header_actions",
      partial: "admin/support_threads/header_actions",
      locals: { thread: self }
    )
    broadcast_replace_to(
      self,
      target: "support_closed_notice",
      partial: "support/closed_notice",
      locals: { thread: self }
    )
    broadcast_replace_to(
      self,
      target: "support_subtitle",
      partial: "support/subtitle",
      locals: { thread: self }
    )
    broadcast_replace_to(
      self,
      target: "support_compose_footer",
      partial: "admin/support_threads/compose_footer",
      locals: { thread: self, message: SupportMessage.new }
    )
  end
end
