class AddCountryCodeToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :country_code, :string
    add_index :users, :country_code
  end
end
