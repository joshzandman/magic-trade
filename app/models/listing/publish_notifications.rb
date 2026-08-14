module Listing::PublishNotifications
  extend ActiveSupport::Concern

  included do
    after_save :track_status_transitions
    after_commit :notify_on_status_transitions, on: [ :create, :update ]
  end

  private

  def track_status_transitions
    return unless saved_change_to_status?

    @just_submitted_for_review = status == "pending" && status_before_last_save != "pending"
    @just_approved = status == "active" && status_before_last_save == "pending"
    @just_published = status == "active" && status_before_last_save != "active"
  end

  def notify_on_status_transitions
    if @just_submitted_for_review
      notify_admins_of_pending_review!
    elsif @just_published
      notify_followers_and_seller_of_live_listing!
      email_seller_listing_approved! if @just_approved
    end
  ensure
    @just_submitted_for_review = false
    @just_approved = false
    @just_published = false
  end

  def notify_admins_of_pending_review!
    path = Rails.application.routes.url_helpers.listing_path(self)
    body = "$#{format("%.2f", price_dollars)} · #{condition_label}"
    notice_title = "Pending approval: “#{self.title}”"

    notify_admins_in_app!(
      title: notice_title,
      body: body,
      url: path,
      kind: "listing_pending",
      skip_user_ids: [ user_id ]
    )
    notify_admins_by_email!
  end

  def notify_admins_by_email!
    seller_email = user.email_address.to_s.strip.downcase
    User.admin_notify_emails.each do |email|
      next if email == seller_email

      # deliver_now: a missing/stuck Solid Queue worker must not swallow review mail.
      AdminMailer.pending_approval(self, to: email).deliver_now
    end
  rescue StandardError => e
    Rails.logger.error("[mail] pending approval email failed listing=#{id}: #{e.class}: #{e.message}")
  end

  def notify_followers_and_seller_of_live_listing!
    path = Rails.application.routes.url_helpers.listing_path(self)
    body = "$#{format("%.2f", price_dollars)} · #{condition_label}"
    notice_title = "#{user.display_name} listed “#{self.title}”"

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

    SavedSearch.find_each do |search|
      next unless search.matches?(self)

      # Followers already got an in-app new-listing alert; still send the ISO email.
      already_in_app = notified_ids.include?(search.user_id)
      search.notify_match!(self, in_app: !already_in_app)
      notified_ids << search.user_id
    end

    # Seller confirmation when listing goes live (admin approval or seed/admin set active).
    unless notified_ids.include?(user_id)
      Notification.notify!(
        user: user,
        kind: "system",
        title: "Live: “#{self.title}”",
        body: "Your listing is approved and visible in the marketplace.",
        url: path,
        notifiable: self
      )
    end

    LiveEvent.record!(
      kind: "listing",
      title: "#{user.display_name} listed “#{title}”",
      body: "$#{format("%.2f", price_dollars)} · #{condition_label}",
      url: path,
      actor: user
    )
  end

  def email_seller_listing_approved!
    return if user.blank? || user.deleted?
    return if user.email_address.blank?

    # deliver_now: approval already committed; don't depend on a background worker.
    ListingMailer.approved(self).deliver_now
  rescue StandardError => e
    Rails.logger.error("[mail] listing approved email failed listing=#{id} to=#{user.email_address}: #{e.class}: #{e.message}")
  end

  def notify_admins_in_app!(title:, body:, url:, kind: "new_listing", skip_user_ids: [])
    admin_email = AppConfig.admin_notify_email.to_s.strip.downcase

    recipients = User.where(role: "admin")
    if admin_email.present?
      recipients = recipients.or(User.where(email_address: admin_email))
    end

    recipients.find_each do |admin|
      next if skip_user_ids.include?(admin.id)

      Notification.notify!(
        user: admin,
        actor: user,
        kind: kind,
        title: title,
        body: body,
        url: url,
        notifiable: self
      )
    end
  end
end
