class SupportMessage < ApplicationRecord
  belongs_to :support_thread
  belongs_to :user

  validates :body, presence: true, length: { maximum: 5_000 }
  validate :sender_is_allowed

  after_create_commit :after_create_hooks

  def preview
    body.to_s.squish.truncate(100)
  end

  def from_staff?
    user&.admin?
  end

  def read_by_recipient?
    return false if support_thread.blank?

    cursor = from_staff? ? support_thread.user_last_read_at : support_thread.admin_last_read_at
    cursor.present? && cursor >= created_at
  end

  def receipt_label
    read_by_recipient? ? "read" : "sent"
  end

  def latest_from_customer?
    return false if from_staff?

    support_thread.latest_customer_message_id == id
  end

  def latest_from_sender?
    if from_staff?
      support_thread.latest_staff_message_id == id
    else
      support_thread.latest_customer_message_id == id
    end
  end

  def previous_from_sender
    scope = support_thread.support_messages.where.not(id: id)
    scope = if from_staff?
      scope.where.not(user_id: support_thread.user_id)
    else
      scope.where(user_id: support_thread.user_id)
    end
    scope.order(created_at: :desc, id: :desc).first
  end

  def first_on_calendar_day?
    range = created_at.in_time_zone.all_day
    earliest_id = support_thread.support_messages.where(created_at: range).order(:created_at, :id).limit(1).pick(:id)
    earliest_id == id
  end

  private

  def sender_is_allowed
    return if support_thread.blank? || user.blank?
    return if user.id == support_thread.user_id
    return if user.admin?

    errors.add(:user, "is not a participant in this support thread")
  end

  def after_create_hooks
    support_thread.touch_last_message!
    if from_staff?
      support_thread.reopen! if support_thread.done?
      support_thread.mark_read_for_admins!
    else
      support_thread.reopen! if support_thread.done?
      support_thread.mark_read_for_user!
    end
    notify_recipients
    broadcast_to_thread
    broadcast_user_badge
    broadcast_member_subtitle
  end

  def broadcast_to_thread
    stream = live_recipient_stream
    return if stream.blank?

    broadcast_remove_to(stream, target: "support_messages_empty")
    if first_on_calendar_day?
      broadcast_append_to(
        stream,
        target: "support_messages",
        partial: "shared/chat_day_divider",
        locals: { time: created_at, prefix: "support" }
      )
    end
    clear_previous_sender_receipt
    broadcast_append_to(
      stream,
      target: "support_messages",
      partial: "support/message",
      locals: { message: self }
    )
  end

  def live_recipient_stream
    if from_staff?
      [ support_thread, support_thread.user ]
    else
      [ support_thread, :staff ]
    end
  end

  def clear_previous_sender_receipt
    previous = previous_from_sender
    return if previous.blank?

    previous.association(:support_thread).target = support_thread
    [
      [ support_thread, support_thread.user ],
      [ support_thread, :staff ]
    ].each do |stream|
      broadcast_replace_to(
        stream,
        target: ActionView::RecordIdentifier.dom_id(previous, :receipt),
        partial: "shared/chat_receipt",
        locals: { message: previous }
      )
    end
  end

  def broadcast_user_badge
    return unless from_staff?

    broadcast_replace_to(
      [ support_thread.user, :support ],
      target: "support_unread_badge",
      partial: "support/unread_badge",
      locals: { count: support_thread.unread_count_for_user }
    )
  end

  def broadcast_member_subtitle
    return unless from_staff?

    broadcast_replace_to(
      support_thread,
      target: "support_subtitle",
      partial: "support/subtitle",
      locals: { thread: support_thread }
    )
  end

  def notify_recipients
    if from_staff?
      notify_customer
    else
      notify_admins
    end
  end

  def notify_customer
    customer = support_thread.user
    return if customer.blank? || customer.id == user_id

    Notification.notify!(
      user: customer,
      actor: user,
      kind: "support_message",
      title: "MagicShire support replied",
      body: preview,
      url: Rails.application.routes.url_helpers.support_path,
      notifiable: self
    )
  end

  def notify_admins
    prior_count = support_thread.support_messages.where.not(id: id).count
    reply = prior_count.positive?
    title = if reply
      "#{user.display_name} replied to support"
    else
      "New support message from #{user.display_name}"
    end
    path = Rails.application.routes.url_helpers.admin_support_thread_path(support_thread)

    User.admin_recipients.where.not(id: user.id).find_each do |admin|
      Notification.notify!(
        user: admin,
        actor: user,
        kind: "support_message",
        title: title,
        body: preview,
        url: path,
        notifiable: self
      )
    end
  end
end
