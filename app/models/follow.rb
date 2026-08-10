class Follow < ApplicationRecord
  belongs_to :follower, class_name: "User"
  belongs_to :followed, class_name: "User"

  validates :followed_id, uniqueness: { scope: :follower_id }
  validate :cannot_follow_self

  after_create_commit :notify_followed

  private

  def cannot_follow_self
    errors.add(:followed, "can't follow yourself") if follower_id == followed_id
  end

  def notify_followed
    Notification.notify!(
      user: followed,
      actor: follower,
      kind: "new_follower",
      title: "#{follower.display_name} followed you",
      body: "You'll show up in their following list. They'll get alerts when you list new items.",
      url: Rails.application.routes.url_helpers.user_path(follower),
      notifiable: self
    )
  end
end
