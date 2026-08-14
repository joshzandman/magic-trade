class SavedSearch < ApplicationRecord
  belongs_to :user

  MAX_QUERY = 80
  MAX_PER_USER = 20

  before_validation :set_query_key

  validates :query, presence: true, length: { maximum: MAX_QUERY }
  validates :query_key, presence: true, uniqueness: { scope: :user_id }
  validate :within_user_limit, on: :create

  scope :recent_first, -> { order(updated_at: :desc) }

  def self.normalize_query(value)
    value.to_s.strip.squeeze(" ")
  end

  def matches?(listing)
    return false if listing.blank? || !listing.active? || query_key.blank?

    haystack = [
      listing.title,
      listing.description,
      listing.user&.first_name,
      listing.user&.last_name,
      listing.user&.name,
      listing.user&.public_name
    ].compact.join(" ").downcase

    haystack.include?(query_key)
  end

  def notify_match!(listing, in_app: true)
    return unless matches?(listing)
    return if user_id == listing.user_id

    if in_app
      Notification.notify!(
        user: user,
        actor: listing.user,
        kind: "saved_search",
        title: "New match for “#{query}”",
        body: "#{listing.title} · $#{format("%.2f", listing.price_dollars)} · #{listing.condition_label}",
        url: Rails.application.routes.url_helpers.listing_path(listing),
        notifiable: listing
      )
    end
    SavedSearchMailer.match_found(self, listing).deliver_later
    update_column(:last_notified_at, Time.current)
  end

  private

  def set_query_key
    self.query = self.class.normalize_query(query)
    self.query_key = query.downcase
  end

  def within_user_limit
    return if user.blank?
    return if user.saved_searches.count < MAX_PER_USER

    errors.add(:base, "You can save up to #{MAX_PER_USER} searches")
  end
end
