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
    url = notification.url.presence || notifications_path

    if notification.support_alert?
      notification.destroy!
    else
      notification.mark_read!
    end

    redirect_to url
  end

  def destroy
    notification = Current.user.notifications.find(params[:id])
    notification.destroy!

    respond_to do |format|
      format.turbo_stream do
        streams = [
          turbo_stream.remove(notification),
          turbo_stream.replace(
            "notifications_badge",
            partial: "notifications/badge",
            locals: { count: Current.user.unread_notifications_count }
          )
        ]
        if Current.user.notifications.none?
          streams << turbo_stream.update(
            "notifications_list",
            partial: "notifications/list",
            locals: { notifications: [] }
          )
        end
        render turbo_stream: streams
      end
      format.html { redirect_to notifications_path, notice: "Alert removed." }
    end
  end

  def destroy_all
    Current.user.notifications.delete_all

    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: [
          turbo_stream.replace("notifications_badge", partial: "notifications/badge", locals: { count: 0 }),
          turbo_stream.update("notifications_list", partial: "notifications/list", locals: { notifications: [] })
        ]
      end
      format.html { redirect_to notifications_path, notice: "All alerts removed." }
    end
  end
end
