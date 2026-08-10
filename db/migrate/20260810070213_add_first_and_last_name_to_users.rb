class AddFirstAndLastNameToUsers < ActiveRecord::Migration[8.0]
  def up
    add_column :users, :first_name, :string
    add_column :users, :last_name, :string

    User.reset_column_information
    User.find_each do |user|
      if user.name.present?
        parts = user.name.to_s.strip.split(/\s+/, 2)
        user.update_columns(
          first_name: parts[0],
          last_name: parts[1].presence || parts[0]
        )
      else
        user.update_columns(first_name: "User", last_name: user.id.to_s)
      end
    end
  end

  def down
    remove_column :users, :first_name
    remove_column :users, :last_name
  end
end
