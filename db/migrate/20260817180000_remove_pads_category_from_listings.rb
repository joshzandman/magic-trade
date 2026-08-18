class RemovePadsCategoryFromListings < ActiveRecord::Migration[8.1]
  def up
    Listing.where(category: "pads").update_all(category: "other")
  end

  def down
    # Pads is no longer a valid category.
  end
end
