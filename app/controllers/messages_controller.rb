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
      # Message appears via ActionCable broadcast; just reset the compose form.
      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: turbo_stream.replace(
            "new_message",
            partial: "messages/form",
            locals: {
              conversation: @conversation,
              message: @conversation.messages.build
            }
          )
        end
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
end
