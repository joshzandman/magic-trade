class Conversation < ApplicationRecord
  belongs_to :listing
  belongs_to :buyer, class_name: "User"
  belongs_to :seller, class_name: "User"
  has_many :messages, dependent: :destroy

  validates :listing_id, uniqueness: { scope: :buyer_id, message: "already has a conversation with this buyer" }
  validate :buyer_is_not_seller
  validate :seller_matches_listing_owner

  scope :for_user, ->(user) {
    where("buyer_id = :id OR seller_id = :id", id: user.id)
  }
  scope :active_for, ->(user) {
    for_user(user).where(
      "(buyer_id = :id AND buyer_archived_at IS NULL) OR (seller_id = :id AND seller_archived_at IS NULL)",
      id: user.id
    )
  }
  scope :archived_for, ->(user) {
    for_user(user).where(
      "(buyer_id = :id AND buyer_archived_at IS NOT NULL) OR (seller_id = :id AND seller_archived_at IS NOT NULL)",
      id: user.id
    )
  }
  scope :recent_first, -> {
    order(Arel.sql("CASE WHEN last_message_at IS NULL THEN 1 ELSE 0 END, last_message_at DESC, updated_at DESC"))
  }

  def self.find_or_create_for!(listing:, buyer:)
    raise ArgumentError, "listing required" if listing.blank?
    raise ArgumentError, "buyer required" if buyer.blank?
    raise ArgumentError, "cannot message your own listing" if listing.user_id == buyer.id

    conversation = find_or_create_by!(listing: listing, buyer: buyer) do |record|
      record.seller = listing.user
    end
    # Re-opening from a listing should unarchive for the buyer.
    conversation.unarchive_for!(buyer) if conversation.archived_for?(buyer)
    conversation
  end

  def participant?(user)
    user.present? && (user.id == buyer_id || user.id == seller_id)
  end

  def other_party(user)
    return seller if user&.id == buyer_id
    return buyer if user&.id == seller_id

    nil
  end

  def role_for(user)
    return :buyer if user&.id == buyer_id
    return :seller if user&.id == seller_id

    nil
  end

  def last_read_at_for(user)
    case role_for(user)
    when :buyer then buyer_last_read_at
    when :seller then seller_last_read_at
    end
  end

  def archived_for?(user)
    case role_for(user)
    when :buyer then buyer_archived_at.present?
    when :seller then seller_archived_at.present?
    else false
    end
  end

  def archive_for!(user)
    case role_for(user)
    when :buyer
      update_column(:buyer_archived_at, Time.current) if buyer_archived_at.nil?
    when :seller
      update_column(:seller_archived_at, Time.current) if seller_archived_at.nil?
    end
  end

  def unarchive_for!(user)
    case role_for(user)
    when :buyer
      update_column(:buyer_archived_at, nil) if buyer_archived_at.present?
    when :seller
      update_column(:seller_archived_at, nil) if seller_archived_at.present?
    end
  end

  def unarchive_all_participants!
    updates = {}
    updates[:buyer_archived_at] = nil if buyer_archived_at.present?
    updates[:seller_archived_at] = nil if seller_archived_at.present?
    update_columns(updates) if updates.any?
  end

  def unread_for?(user)
    unread_count_for(user).positive?
  end

  def unread_count_for(user)
    read_at = last_read_at_for(user)
    scope = messages.where.not(user_id: user.id)
    if read_at.present?
      scope = scope.where("created_at > ?", read_at)
    end
    scope.count
  end

  def mark_read_for!(user)
    now = Time.current
    case role_for(user)
    when :buyer
      update_column(:buyer_last_read_at, now)
    when :seller
      update_column(:seller_last_read_at, now)
    end
  end

  def last_message
    messages.order(created_at: :desc).first
  end

  def touch_last_message!
    update_column(:last_message_at, Time.current)
  end

  private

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
