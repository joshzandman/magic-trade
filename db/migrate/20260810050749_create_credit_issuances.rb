class CreateCreditIssuances < ActiveRecord::Migration[8.0]
  def change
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
  end
end
