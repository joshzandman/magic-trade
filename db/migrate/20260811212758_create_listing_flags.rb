class CreateListingFlags < ActiveRecord::Migration[8.1]
  def change
    create_table :listing_flags do |t|
      t.references :listing, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.text :note, null: false

      t.timestamps
    end

    add_index :listing_flags, [ :listing_id, :user_id ], unique: true
  end
end
