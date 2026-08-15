class AddIncludesInstructionsToListings < ActiveRecord::Migration[8.1]
  def change
    add_column :listings, :includes_instructions, :boolean, default: true, null: false
  end
end
