class Message < ApplicationRecord
  belongs_to :conversation
  belongs_to :user

  validates :body, presence: true, length: { maximum: 5_000 }
  validate :sender_is_participant

  after_create_commit :after_create_hooks

  def preview
    body.to_s.squish.truncate(100)
  end

  def read_by_recipient?
    recipient = conversation&.other_party(user)
    return false if recipient.blank?

    cursor = conversation.last_read_at_for(recipient)
    cursor.present? && cursor >= created_at
  end

  def receipt_label
    read_by_recipient? ? "read" : "sent"
  end

  def latest_from_sender?
    conversation.latest_message_id_from(user_id) == id
  end

  def first_on_calendar_day?
    range = created_at.in_time_zone.all_day
    earliest_id = conversation.messages.where(created_at: range).order(:created_at, :id).limit(1).pick(:id)
    earliest_id == id
  end

  private

  def sender_is_participant
    return if conversation.blank? || user.blank?
    return if conversation.participant?(user)

    errors.add(:user, "is not a participant in this conversation")
  end

  def after_create_hooks
    conversation.touch_last_message!
    conversation.mark_read_for!(user)
    # New activity brings the thread back for both participants.
    conversation.unarchive_all_participants!
    # Notify first so a Cable/broadcast glitch never skips the in-app alert.
    notify_recipient
    broadcast_to_thread
  end

  def broadcast_to_thread
    broadcast_remove_to(conversation, target: "messages_empty")
    if first_on_calendar_day?
      broadcast_append_to(
        conversation,
        target: "messages",
        partial: "shared/chat_day_divider",
        locals: { time: created_at, prefix: "chat" }
      )
    end
    clear_previous_sender_receipt
    broadcast_append_to(
      conversation,
      target: "messages",
      partial: "messages/message",
      locals: { message: self }
    )
  end

  def clear_previous_sender_receipt
    previous = conversation.messages
      .where(user_id: user_id)
      .where.not(id: id)
      .order(created_at: :desc, id: :desc)
      .first
    return if previous.blank?

    previous.association(:conversation).target = conversation
    broadcast_replace_to(
      conversation,
      target: ActionView::RecordIdentifier.dom_id(previous, :receipt),
      partial: "shared/chat_receipt",
      locals: { message: previous }
    )
  end

  def notify_recipient
    recipient = conversation.other_party(user)
    return if recipient.blank?

    path = Rails.application.routes.url_helpers.conversation_path(conversation)
    listing_title = conversation.listing.title.to_s.truncate(48)
    # Prior messages exclude this one only if count was already > 1 after insert.
    prior_count = conversation.messages.where.not(id: id).count
    reply = prior_count.positive?

    title = if reply
      "#{user.display_name} replied"
    else
      "New message from #{user.display_name}"
    end

    body = "“#{listing_title}” · #{preview}"

    Notification.notify!(
      user: recipient,
      actor: user,
      kind: "new_message",
      title: title,
      body: body,
      url: path,
      notifiable: self
    )
  end
end
