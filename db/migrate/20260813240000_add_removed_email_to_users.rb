class AddRemovedEmailToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :removed_email, :string
  end
end
