# frozen_string_literal: true

class AddEmailNotifiedAtToMessages < ActiveRecord::Migration[8.1]
  def change
    add_column :messages, :email_notified_at, :datetime
  end
end
