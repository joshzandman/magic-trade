class AddPublicNameToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :public_name, :string
  end
end
