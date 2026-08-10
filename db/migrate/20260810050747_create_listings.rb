class CreateListings < ActiveRecord::Migration[8.0]
  def change
    create_table :listings do |t|
      t.references :user, null: false, foreign_key: true
      t.string :title, null: false
      t.text :description
      t.string :condition, null: false, default: "good"
      t.integer :price_cents, null: false
      t.string :currency, null: false, default: "USD"
      t.string :status, null: false, default: "draft"
      t.string :product_url

      t.timestamps
    end
    add_index :listings, :status
  end
end
