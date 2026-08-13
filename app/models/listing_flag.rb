class ListingFlag < ApplicationRecord
  belongs_to :listing
  belongs_to :user

  validates :note, presence: true, length: { maximum: 2_000 }
  validates :listing_id, uniqueness: { scope: :user_id, message: "has already been flagged by you" }
  validate :cannot_flag_own_listing

  after_create_commit :notify_admins

  private

  def cannot_flag_own_listing
    return if listing.blank? || user.blank?
    return if listing.user_id != user_id

    errors.add(:base, "You can’t flag your own listing")
  end

  def notify_admins
    path = Rails.application.routes.url_helpers.listing_path(listing)
    title = "Listing flagged: “#{listing.title.to_s.truncate(48)}”"
    body = "#{user.display_name}: #{note.to_s.squish.truncate(280)}"

    User.admin_recipients.find_each do |admin|
      next if admin.id == user_id

      Notification.notify!(
        user: admin,
        actor: user,
        kind: "listing_flagged",
        title: title,
        body: body,
        url: path,
        notifiable: self
      )
    end

    LiveEvent.record!(
      kind: "flag",
      title: title,
      body: body,
      url: path,
      actor: user
    )
  end
end
