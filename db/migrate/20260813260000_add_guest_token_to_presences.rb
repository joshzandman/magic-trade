class AddGuestTokenToPresences < ActiveRecord::Migration[8.1]
  def change
    change_column_null :presences, :user_id, true
    add_column :presences, :guest_token, :string
    add_index :presences, :guest_token, unique: true
  end
end
