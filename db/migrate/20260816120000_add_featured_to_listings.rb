class AddFeaturedToListings < ActiveRecord::Migration[8.1]
  def change
    add_column :listings, :featured, :boolean, null: false, default: false
    add_index :listings, :featured
  end
end
