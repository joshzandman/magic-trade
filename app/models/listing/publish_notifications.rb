module Listing::PublishNotifications
  extend ActiveSupport::Concern

  included do
    after_save :track_published_transition
    after_commit :notify_on_published, on: [ :create, :update ]
  end

  private

  def track_published_transition
    @just_published = saved_change_to_status? &&
                      status == "active" &&
                      status_before_last_save != "active"
  end

  def notify_on_published
    return unless @just_published

    path = Rails.application.routes.url_helpers.listing_path(self)
    body = "$#{format("%.2f", price_dollars)} · #{condition_label}"
    notice_title = "#{user.display_name} listed “#{title}”"

    notified_ids = Set.new

    user.followers.find_each do |follower|
      Notification.notify!(
        user: follower,
        actor: user,
        kind: "new_listing",
        title: notice_title,
        body: body,
        url: path,
        notifiable: self
      )
      notified_ids << follower.id
    end

    notify_admins_in_app!(title: notice_title, body: body, url: path, skip_user_ids: notified_ids)
  ensure
    @just_published = false
  end

  def notify_admins_in_app!(title:, body:, url:, skip_user_ids: [])
    admin_email = AppConfig.admin_notify_email.to_s.strip.downcase

    recipients = User.where(role: "admin")
    if admin_email.present?
      recipients = recipients.or(User.where(email_address: admin_email))
    end

    recipients.find_each do |admin|
      next if admin.id == user_id
      next if skip_user_ids.include?(admin.id)

      Notification.notify!(
        user: admin,
        actor: user,
        kind: "new_listing",
        title: title,
        body: body,
        url: url,
        notifiable: self
      )
    end
  end
end
