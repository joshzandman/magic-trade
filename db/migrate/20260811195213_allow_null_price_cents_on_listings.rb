class AllowNullPriceCentsOnListings < ActiveRecord::Migration[8.0]
  def change
    change_column_null :listings, :price_cents, true
  end
end
