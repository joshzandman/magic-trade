module Admin
  class SupportMessagesController < BaseController
    before_action :set_thread

    def create
      if @thread.messaging_blocked?
        redirect_to admin_support_thread_path(@thread), alert: "This member is no longer active. Replies are disabled."
        return
      end

      @message = @thread.support_messages.build(message_params)
      @message.user = Current.user

      if @message.save
        @thread.reload
        respond_to do |format|
          format.turbo_stream do
            streams = [ turbo_stream.remove("support_messages_empty") ]
            if @message.first_on_calendar_day?
              streams << turbo_stream.append(
                "support_messages",
                partial: "shared/chat_day_divider",
                locals: { time: @message.created_at, prefix: "support" }
              )
            end
            streams << turbo_stream.append(
              "support_messages",
              partial: "support/message",
              locals: { message: @message }
            )
            render turbo_stream: streams + [
              turbo_stream.replace(
                "support_thread_header_actions",
                partial: "admin/support_threads/header_actions",
                locals: { thread: @thread }
              ),
              turbo_stream.replace(
                "support_compose_footer",
                partial: "admin/support_threads/compose_footer",
                locals: { thread: @thread, message: SupportMessage.new }
              )
            ]
          end
          format.html { redirect_to admin_support_thread_path(@thread) }
        end
      else
        @messages = @thread.support_messages.includes(:user).order(created_at: :asc)
        respond_to do |format|
          format.turbo_stream do
            render turbo_stream: turbo_stream.replace(
              "new_support_message",
              partial: "support/form",
              locals: {
                thread: @thread,
                message: @message,
                url: admin_support_thread_messages_path(@thread)
              }
            ), status: :unprocessable_entity
          end
          format.html { render "admin/support_threads/show", status: :unprocessable_entity }
        end
      end
    end

    private

    def set_thread
      @thread = SupportThread.find(params[:support_thread_id])
    end

    def message_params
      params.require(:support_message).permit(:body)
    end
  end
end
