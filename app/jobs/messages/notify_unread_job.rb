# frozen_string_literal: true

module Messages
  class NotifyUnreadJob < ApplicationJob
    queue_as :default

    def perform(message_id)
      message = Message.find_by(id: message_id)
      return if message.blank?

      message.notify_unread_by_email!
    end
  end
end
