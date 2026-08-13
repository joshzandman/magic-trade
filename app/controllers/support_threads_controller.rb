class SupportThreadsController < ApplicationController
  def show
    if Current.user.admin?
      redirect_to admin_support_threads_path
      return
    end

    @thread = Current.user.support_thread
    @messages = if @thread
      @thread.support_messages.includes(:user).order(created_at: :asc)
    else
      SupportMessage.none
    end
    @message = SupportMessage.new
    @thread&.mark_read_for_user!
  end

  def read
    if Current.user.admin?
      head :ok
      return
    end

    thread = Current.user.support_thread
    thread&.mark_read_for_user!

    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: turbo_stream.replace(
          "support_unread_badge",
          partial: "support/unread_badge",
          locals: { count: 0 }
        )
      end
      format.html { redirect_to support_path }
      format.json { head :ok }
    end
  end
end
