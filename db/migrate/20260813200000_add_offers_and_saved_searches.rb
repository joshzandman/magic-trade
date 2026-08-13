class AddOffersAndSavedSearches < ActiveRecord::Migration[8.1]
  def change
    add_column :listings, :offers_enabled, :boolean, null: false, default: true
    add_column :listings, :offer_min_cents, :integer

    create_table :offers do |t|
      t.references :listing, null: false, foreign_key: true
      t.references :buyer, null: false, foreign_key: { to_table: :users }
      t.references :seller, null: false, foreign_key: { to_table: :users }
      t.integer :amount_cents, null: false
      t.string :status, null: false, default: "pending"
      t.string :last_offered_by, null: false, default: "buyer"
      t.datetime :responded_at
      t.datetime :accepted_at

      t.timestamps
    end

    add_index :offers, [ :listing_id, :buyer_id ]
    add_index :offers, :status

    add_reference :orders, :offer, foreign_key: true

    create_table :saved_searches do |t|
      t.references :user, null: false, foreign_key: true
      t.string :query, null: false
      t.string :query_key, null: false
      t.datetime :last_notified_at

      t.timestamps
    end

    add_index :saved_searches, [ :user_id, :query_key ], unique: true
  end
end
