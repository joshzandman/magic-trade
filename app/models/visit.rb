class Visit < ApplicationRecord
  KINDS = %w[member guest].freeze
  DAYS = 14

  belongs_to :user, optional: true

  validates :kind, inclusion: { in: KINDS }
  validates :visitor_key, presence: true
  validates :visited_on, presence: true
  validates :visitor_key, uniqueness: { scope: :visited_on }

  def self.record!(user: nil, guest_token: nil)
    if user
      rec = find_or_initialize_by(visitor_key: "u:#{user.id}", visited_on: Date.current)
      rec.kind = "member"
      rec.user = user
    elsif guest_token.present?
      rec = find_or_initialize_by(visitor_key: "g:#{guest_token}", visited_on: Date.current)
      rec.kind = "guest"
    else
      return false
    end

    return false if rec.persisted?

    rec.save!
    broadcast_daily
    true
  rescue ActiveRecord::RecordNotUnique
    false
  end

  def self.daily_totals(days: DAYS)
    start_on = days.days.ago.to_date
    grouped = where("visited_on >= ?", start_on).group(:visited_on, :kind).count

    (start_on..Date.current).map do |date|
      members = grouped[[ date, "member" ]].to_i
      guests = grouped[[ date, "guest" ]].to_i
      { date: date, members: members, guests: guests, total: members + guests }
    end.reverse
  end

  def self.today_total
    where(visited_on: Date.current).count
  end

  def self.broadcast_daily
    Turbo::StreamsChannel.broadcast_replace_to(
      LiveEvent::STREAM,
      target: "admin_live_visits",
      partial: "admin/live/visits",
      locals: { days: daily_totals, today_total: today_total }
    )
  end
end
