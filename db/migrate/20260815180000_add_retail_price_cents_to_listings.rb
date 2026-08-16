class AddRetailPriceCentsToListings < ActiveRecord::Migration[8.1]
  def change
    add_column :listings, :retail_price_cents, :integer
  end
end
