class Notification < ApplicationRecord
  belongs_to :user
  belongs_to :actor, class_name: "User", optional: true
  belongs_to :notifiable, polymorphic: true, optional: true

  KINDS = %w[new_follower new_listing listing_pending order_paid order_shipped review_request new_message support_message listing_flagged saved_search new_offer offer_accepted offer_declined offer_countered system].freeze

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
    return if read?

    update!(read_at: Time.current)
    # Opening a message alert should also clear the conversation unread badge.
    sync_conversation_read_state!
    sync_support_read_state!
  end

  def support_alert?
    kind == "support_message" ||
      (kind == "system" && (notifiable.is_a?(SupportThread) || url.to_s.start_with?("/support")))
  end

  private

  def sync_conversation_read_state!
    return unless kind == "new_message"

    conversation = conversation_for_message_alert
    return unless conversation&.participant?(user)

    conversation.mark_read_for!(user)
  end

  def conversation_for_message_alert
    if notifiable.is_a?(Message)
      notifiable.conversation
    elsif url.present?
      id = url.to_s[%r{/conversations/(\d+)}, 1]
      Conversation.find_by(id: id) if id
    end
  end

  def sync_support_read_state!
    return unless kind == "support_message"

    thread = support_thread_for_alert
    return if thread.blank?

    if thread.user_id == user_id
      thread.mark_read_for_user!
    elsif user.admin?
      thread.mark_read_for_admins!
    end
  end

  def support_thread_for_alert
    if notifiable.is_a?(SupportMessage)
      notifiable.support_thread
    elsif url.to_s.start_with?("/support")
      user.support_thread
    elsif (id = url.to_s[%r{/admin/support_threads/(\d+)}, 1])
      SupportThread.find_by(id: id)
    end
  end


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
