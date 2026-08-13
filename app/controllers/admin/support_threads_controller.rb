module Admin
  class SupportThreadsController < BaseController
    before_action :set_thread, only: %i[show resolve]

    def index
      @filter = params[:filter].to_s == "done" ? "done" : "open"
      scope = SupportThread.public_send(@filter).with_messages.includes(:user).recent_first
      @support_threads = scope
      @open_count = SupportThread.open.with_messages.count
      @done_count = SupportThread.done.with_messages.count
    end

    def show
      @messages = @thread.support_messages.includes(:user).order(created_at: :asc)
      @message = SupportMessage.new
      @thread.mark_read_for_admins!
    end

    def resolve
      @thread.resolve!(Current.user)
      redirect_to admin_support_thread_path(@thread), notice: "Marked this chat as closed."
    rescue ArgumentError, ActiveRecord::RecordInvalid => e
      redirect_to admin_support_thread_path(@thread), alert: e.message
    end

    private

    def set_thread
      @thread = SupportThread.find(params[:id])
    end
  end
end
