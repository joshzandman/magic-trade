class SupportMessagesController < ApplicationController
  def create
    if Current.user.admin?
      redirect_to admin_support_threads_path, alert: "Reply from the admin support inbox."
      return
    end

    if Current.user.inactive?
      redirect_to support_path, alert: "This account is no longer active."
      return
    end

    body = params.dig(:support_message, :body).to_s
    @message = SupportMessage.new(body: body, user: Current.user)

    if body.strip.blank?
      @message.errors.add(:body, "can't be blank")
      return render_failure
    end

    SupportThread.transaction do
      @thread = SupportThread.find_or_create_for!(Current.user)
      @message.support_thread = @thread
      raise ActiveRecord::Rollback unless @message.save
    end

    if @message.persisted?
      respond_to do |format|
        format.turbo_stream { render_success_stream }
        format.html { redirect_to support_path }
      end
    else
      @thread = Current.user.support_thread
      render_failure
    end
  rescue ArgumentError, ActiveRecord::RecordInvalid => e
    redirect_back fallback_location: support_path, alert: e.message.presence || "Couldn’t send message."
  end

  private

  def render_success_stream
    @thread.reload
    @messages = @thread.support_messages.includes(:user).order(created_at: :asc)
    streams = [
      turbo_stream.replace(
        "support_unread_badge",
        partial: "support/unread_badge",
        locals: { count: 0 }
      )
    ]

    # First message: replace the panel so the live stream subscription starts.
    if @thread.support_messages.one?
      streams << turbo_stream.replace(
        "support_widget_body",
        partial: "support/widget_body",
        locals: widget_locals
      )
      streams << turbo_stream.replace(
        "support_page_body",
        partial: "support/page_body",
        locals: widget_locals.merge(page: true)
      )
    else
      streams << turbo_stream.remove("support_messages_empty")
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
      streams << turbo_stream.replace(
        "support_thread_status",
        partial: "support/status_badge",
        locals: { thread: @thread }
      )
      streams << turbo_stream.replace(
        "support_closed_notice",
        partial: "support/closed_notice",
        locals: { thread: @thread }
      )
      streams << turbo_stream.replace(
        "new_support_message",
        partial: "support/form",
        locals: { thread: @thread, message: SupportMessage.new, url: support_messages_path }
      )
    end

    render turbo_stream: streams
  end

  def render_failure
    @thread ||= Current.user.support_thread
    @messages = if @thread
      @thread.support_messages.includes(:user).order(created_at: :asc)
    else
      SupportMessage.none
    end

    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: turbo_stream.replace(
          "new_support_message",
          partial: "support/form",
          locals: { thread: @thread, message: @message, url: support_messages_path }
        ), status: :unprocessable_entity
      end
      format.html { render "support_threads/show", status: :unprocessable_entity }
    end
  end

  def widget_locals
    {
      thread: @thread,
      messages: @messages,
      message: SupportMessage.new
    }
  end
end
