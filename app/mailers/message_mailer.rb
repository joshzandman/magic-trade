# frozen_string_literal: true

class MessageMailer < ApplicationMailer
  def unread(message)
    @message = message
    @conversation = message.conversation
    @sender = message.user
    @recipient = message.recipient
    @listing = @conversation.listing

    mail(
      to: @recipient.email_address,
      subject: "#{@sender.display_name} sent you a message on MagicShire"
    )
  end
end
