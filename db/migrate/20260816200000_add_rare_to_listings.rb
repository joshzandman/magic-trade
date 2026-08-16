class AddRareToListings < ActiveRecord::Migration[8.1]
  def change
    add_column :listings, :rare, :boolean, null: false, default: false
    add_index :listings, :rare
  end
end
