class AddPhotosOrderToListings < ActiveRecord::Migration[8.0]
  def change
    add_column :listings, :photos_order, :json, default: [], null: false
  end
end
