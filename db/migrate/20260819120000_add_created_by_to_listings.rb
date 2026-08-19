class AddCreatedByToListings < ActiveRecord::Migration[8.1]
  def change
    add_column :listings, :created_by, :string
  end
end
