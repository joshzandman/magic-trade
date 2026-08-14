class AddSlugToListings < ActiveRecord::Migration[8.1]
  def up
    add_column :listings, :slug, :string
    add_index :listings, :slug, unique: true

    Listing.reset_column_information
    Listing.find_each do |listing|
      next if listing.slug.present?

      listing.update_column(:slug, Listing.unique_slug_from(listing.title.presence || "listing", exclude_id: listing.id))
    end
  end

  def down
    remove_index :listings, :slug
    remove_column :listings, :slug
  end
end
