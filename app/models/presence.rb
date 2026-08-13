class Presence < ApplicationRecord
  TTL = 45.seconds

  belongs_to :user

  validates :user_id, uniqueness: true

  scope :online, -> { where("seen_at > ?", TTL.ago).order(seen_at: :desc) }

  def self.heartbeat!(user, path: nil)
    return if user.blank?

    rec = find_or_initialize_by(user: user)
    rec.path = sanitize_path(path)
    rec.seen_at = Time.current
    rec.save!
    prune_stale
    broadcast_presence
    rec
  end

  def self.prune_stale
    where("seen_at <= ?", TTL.ago).delete_all
  end

  def self.broadcast_presence
    viewers = online.includes(:user).limit(12)
    Turbo::StreamsChannel.broadcast_replace_to(
      LiveEvent::STREAM,
      target: "admin_live_presence",
      partial: "admin/live/presence",
      locals: { viewers: viewers, count: online.count }
    )
  end

  def self.sanitize_path(raw)
    path = raw.to_s.strip
    return "/" if path.blank? || !path.start_with?("/") || path.start_with?("//")

    path.split("?", 2).first.truncate(200)
  end
end
