class LiveEvent < ApplicationRecord
  STREAM = "admin_live"
  KEEP = 80
  KINDS = %w[sale listing offer signup flag].freeze

  LABELS = {
    "sale" => "Sold",
    "listing" => "Listed",
    "offer" => "Offer",
    "signup" => "Joined",
    "flag" => "Flagged"
  }.freeze

  belongs_to :actor, class_name: "User", optional: true

  validates :kind, inclusion: { in: KINDS }
  validates :title, presence: true

  scope :recent, -> { order(created_at: :desc) }

  after_create_commit :broadcast_create

  def self.record!(kind:, title:, body: nil, url: nil, actor: nil)
    event = create!(
      kind: kind,
      title: title,
      body: body,
      url: sanitize_url(url),
      actor: actor
    )
    prune!
    event
  end

  def self.prune!
    cutoff = recent.offset(KEEP).limit(1).pick(:id)
    where("id <= ?", cutoff).delete_all if cutoff
  end

  def self.sanitize_url(raw)
    path = raw.to_s.strip
    return if path.blank? || !path.start_with?("/") || path.start_with?("//")

    path
  end

  def kind_label
    LABELS[kind] || kind.to_s.humanize
  end

  def internal_url
    self.class.sanitize_url(url)
  end

  def kind_badge_class
    case kind
    when "sale" then "badge-success"
    when "listing" then "badge-gold"
    when "offer" then "badge-warn"
    when "flag" then "badge-danger"
    else "badge-muted"
    end
  end

  private

  def broadcast_create
    broadcast_remove_to STREAM, target: "admin_live_empty"
    broadcast_prepend_to(
      STREAM,
      target: "admin_live_events",
      partial: "admin/live/event",
      locals: { event: self }
    )
  end
end
