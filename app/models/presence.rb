class Presence < ApplicationRecord
  TTL = 45.seconds

  belongs_to :user, optional: true

  validates :user_id, uniqueness: true, allow_nil: true
  validates :guest_token, uniqueness: true, allow_nil: true
  validate :member_or_guest

  scope :online, -> { where("seen_at > ?", TTL.ago).order(seen_at: :desc) }
  scope :members, -> { where.not(user_id: nil) }
  scope :guests, -> { where(user_id: nil) }

  def self.heartbeat!(user: nil, guest_token: nil, path: nil)
    rec = if user
      find_or_initialize_by(user: user)
    elsif guest_token.present?
      find_or_initialize_by(guest_token: guest_token.to_s)
    end
    return if rec.blank?

    rec.user = user if user
    rec.guest_token = user ? nil : guest_token.to_s
    rec.path = sanitize_path(path)
    rec.seen_at = Time.current
    rec.save!
    Visit.record!(user: user, guest_token: user ? nil : guest_token)
    prune_stale
    broadcast_presence
    rec
  end

  def self.prune_stale
    where("seen_at <= ?", TTL.ago).delete_all
  end

  def self.broadcast_presence
    members = online.members.includes(:user).limit(12)
    Turbo::StreamsChannel.broadcast_replace_to(
      LiveEvent::STREAM,
      target: "admin_live_presence",
      partial: "admin/live/presence",
      locals: {
        viewers: members,
        member_count: online.members.count,
        guest_count: online.guests.count
      }
    )
  end

  def self.sanitize_path(raw)
    path = raw.to_s.strip
    return "/" if path.blank? || !path.start_with?("/") || path.start_with?("//")

    path.split("?", 2).first.truncate(200)
  end

  def guest?
    user_id.blank?
  end

  private

  def member_or_guest
    return if user_id.present? ^ guest_token.present?

    errors.add(:base, "Presence must belong to a member or a guest")
  end
end
