class NotificationsController < ApplicationController
  def index
    @notifications = Current.user.notifications.newest.limit(50)
  end

  def mark_all_read
    Current.user.notifications.unread.update_all(read_at: Time.current)
    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: [
          turbo_stream.replace("notifications_badge", partial: "notifications/badge", locals: { count: 0 }),
          turbo_stream.update("notifications_list", partial: "notifications/list", locals: {
            notifications: Current.user.notifications.newest.limit(50)
          })
        ]
      end
      format.html { redirect_to notifications_path, notice: "All caught up." }
    end
  end

  def mark_read
    notification = Current.user.notifications.find(params[:id])
    notification.mark_read!

    if notification.url.present?
      redirect_to notification.url
    else
      redirect_to notifications_path
    end
  end
end
