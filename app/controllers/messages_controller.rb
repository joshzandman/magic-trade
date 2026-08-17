class MessagesController < ApplicationController
  before_action :set_conversation

  def create
    if @conversation.messaging_blocked?
      redirect_to @conversation, alert: "This user is no longer active. You can’t send messages."
      return
    end

    @message = @conversation.messages.build(message_params)
    @message.user = Current.user

    if @message.save
      # Echo the bubble in this response so Chrome still shows it if ActionCable is down.
      # The other participant gets the live append over their conversation stream.
      respond_to do |format|
        format.turbo_stream { render turbo_stream: sender_message_streams }
        format.html { redirect_to @conversation }
      end
    else
      @messages = @conversation.messages.includes(:user).order(created_at: :asc)
      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: turbo_stream.replace(
            "new_message",
            partial: "messages/form",
            locals: { conversation: @conversation, message: @message }
          ), status: :unprocessable_entity
        end
        format.html { render "conversations/show", status: :unprocessable_entity }
      end
    end
  end

  private

  def set_conversation
    @conversation = Conversation.for_user(Current.user).find(params[:conversation_id])
  end

  def message_params
    params.require(:message).permit(:body)
  end

  def sender_message_streams
    streams = [ turbo_stream.remove("messages_empty") ]
    if @message.first_on_calendar_day?
      streams << turbo_stream.append(
        "messages",
        partial: "shared/chat_day_divider",
        locals: { time: @message.created_at, prefix: "chat" }
      )
    end
    previous = @message.previous_from_sender
    if previous
      streams << turbo_stream.replace(
        helpers.dom_id(previous, :receipt),
        partial: "shared/chat_receipt",
        locals: { message: previous }
      )
    end
    streams << turbo_stream.append("messages", partial: "messages/message", locals: { message: @message })
    streams << turbo_stream.replace(
      "new_message",
      partial: "messages/form",
      locals: {
        conversation: @conversation,
        message: @conversation.messages.build
      }
    )
    streams
  end
end
