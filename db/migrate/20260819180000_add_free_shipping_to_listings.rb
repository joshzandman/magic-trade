class AddFreeShippingToListings < ActiveRecord::Migration[8.1]
  def change
    add_column :listings, :free_shipping, :boolean, null: false, default: false
  end
end
