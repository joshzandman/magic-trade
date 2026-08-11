class DropStoreCreditArtifacts < ActiveRecord::Migration[8.0]
  def up
    drop_table :credit_issuances, if_exists: true

    if column_exists?(:users, :shopify_credit_email)
      remove_column :users, :shopify_credit_email, :string
    end
  end

  def down
    create_table :credit_issuances do |t|
      t.references :order, null: false, foreign_key: true, index: { unique: true }
      t.references :user, null: false, foreign_key: true
      t.integer :amount_cents, null: false
      t.string :status, null: false, default: "pending"
      t.string :shopify_gift_card_id
      t.string :shopify_last_characters
      t.json :shopify_payload
      t.datetime :issued_at
      t.text :error_message
      t.timestamps
    end
    add_index :credit_issuances, :status

    add_column :users, :shopify_credit_email, :string unless column_exists?(:users, :shopify_credit_email)
  end
end
