class AddViewsToListings < ActiveRecord::Migration[8.1]
  def change
    add_column :listings, :views_count, :integer, default: 0, null: false

    create_table :listing_views do |t|
      t.references :listing, null: false, foreign_key: true
      t.string :visitor_key, null: false
      t.datetime :created_at, null: false
    end

    add_index :listing_views, [ :listing_id, :visitor_key ], unique: true
  end
end
