class Conversation < ApplicationRecord
  belongs_to :listing
  belongs_to :buyer, class_name: "User"
  belongs_to :seller, class_name: "User"
  has_many :messages, dependent: :destroy

  # Per-participant columns keyed by role (archive + read state).
  ROLE_COLUMNS = {
    buyer: { archived_at: :buyer_archived_at, last_read_at: :buyer_last_read_at },
    seller: { archived_at: :seller_archived_at, last_read_at: :seller_last_read_at }
  }.freeze

  validates :listing_id, uniqueness: { scope: :buyer_id, message: "already has a conversation with this buyer" }
  validate :buyer_is_not_seller
  validate :seller_matches_listing_owner

  scope :for_user, ->(user) {
    where("buyer_id = :id OR seller_id = :id", id: user.id)
  }
  # Only threads that actually have messages (no empty shells from abandoned composes).
  scope :with_messages, -> { where.not(last_message_at: nil) }
  scope :active_for, ->(user) {
    with_messages.for_user(user).where(
      "(buyer_id = :id AND buyer_archived_at IS NULL) OR (seller_id = :id AND seller_archived_at IS NULL)",
      id: user.id
    )
  }
  scope :archived_for, ->(user) {
    with_messages.for_user(user).where(
      "(buyer_id = :id AND buyer_archived_at IS NOT NULL) OR (seller_id = :id AND seller_archived_at IS NOT NULL)",
      id: user.id
    )
  }
  scope :recent_first, -> {
    order(Arel.sql("CASE WHEN last_message_at IS NULL THEN 1 ELSE 0 END, last_message_at DESC, updated_at DESC"))
  }

  def self.find_for(listing:, buyer:)
    raise ArgumentError, "listing required" if listing.blank?
    raise ArgumentError, "buyer required" if buyer.blank?

    find_by(listing: listing, buyer: buyer)
  end

  def self.find_or_create_for!(listing:, buyer:)
    raise ArgumentError, "listing required" if listing.blank?
    raise ArgumentError, "buyer required" if buyer.blank?
    raise ArgumentError, "cannot message your own listing" if listing.user_id == buyer.id

    find_or_create_by!(listing: listing, buyer: buyer) do |record|
      record.seller = listing.user
    end
    # Unarchive only happens when a new message is sent (Message after_create hooks).
  end

  def participant?(user)
    user.present? && (user.id == buyer_id || user.id == seller_id)
  end

  def other_party(user)
    return seller if user&.id == buyer_id
    return buyer if user&.id == seller_id

    nil
  end

  def stream_for(user)
    [ self, user ]
  end

  def participant_streams
    [ buyer, seller ].compact.map { |user| stream_for(user) }
  end

  def messaging_blocked?
    buyer&.inactive? || seller&.inactive?
  end

  def role_for(user)
    return :buyer if user&.id == buyer_id
    return :seller if user&.id == seller_id

    nil
  end

  def last_read_at_for(user)
    col = role_column(user, :last_read_at)
    col && self[col]
  end

  def archived_for?(user)
    col = role_column(user, :archived_at)
    col.present? && self[col].present?
  end

  def archive_for!(user)
    col = role_column(user, :archived_at)
    return unless col
    update_column(col, Time.current) if self[col].nil?
  end

  def unarchive_for!(user)
    col = role_column(user, :archived_at)
    return unless col
    update_column(col, nil) if self[col].present?
  end

  def unarchive_all_participants!
    updates = {}
    ROLE_COLUMNS.each_value do |cols|
      col = cols[:archived_at]
      updates[col] = nil if self[col].present?
    end
    update_columns(updates) if updates.any?
  end

  def unread_for?(user)
    unread_count_for(user).positive?
  end

  def unread_count_for(user)
    read_at = last_read_at_for(user)
    scope = messages.where.not(user_id: user.id)
    scope = scope.where("created_at > ?", read_at) if read_at.present?
    scope.count
  end

  def mark_read_for!(user)
    col = role_column(user, :last_read_at)
    return unless col
    update_column(col, Time.current)
    # Viewing the thread clears matching in-app message alerts for this user.
    clear_message_alerts_for!(user)
    broadcast_receipt_for_messages_from(other_party(user))
  end

  def latest_message_id_from(user_id)
    messages.where(user_id: user_id).order(created_at: :desc, id: :desc).limit(1).pick(:id)
  end

  def broadcast_receipt_for_messages_from(sender)
    return if sender.blank?

    message = messages.where(user_id: sender.id).order(created_at: :desc, id: :desc).first
    return if message.blank?

    message.association(:conversation).target = self
    participant_streams.each do |stream|
      broadcast_replace_to(
        stream,
        target: ActionView::RecordIdentifier.dom_id(message, :receipt),
        partial: "shared/chat_receipt",
        locals: { message: message }
      )
    end
  end

  # Mark unread new_message notifications for this conversation as read.
  def clear_message_alerts_for!(user)
    return if user.blank?

    message_ids = messages.limit(500).pluck(:id)
    return if message_ids.empty?

    user.notifications
      .unread
      .where(kind: "new_message", notifiable_type: "Message", notifiable_id: message_ids)
      .update_all(read_at: Time.current)
  end

  def last_message
    messages.order(created_at: :desc).first
  end

  def touch_last_message!
    update_column(:last_message_at, Time.current)
  end

  private

  def role_column(user, key)
    role = role_for(user)
    ROLE_COLUMNS.dig(role, key)
  end

  def buyer_is_not_seller
    return if buyer_id.blank? || seller_id.blank?
    return if buyer_id != seller_id

    errors.add(:buyer, "cannot be the same as the seller")
  end

  def seller_matches_listing_owner
    return if listing.blank? || seller_id.blank?
    return if listing.user_id == seller_id

    errors.add(:seller, "must be the listing owner")
  end
end
