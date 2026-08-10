class CreateOrders < ActiveRecord::Migration[8.0]
  def change
    create_table :orders do |t|
      t.references :listing, null: false, foreign_key: true
      t.references :buyer, null: false, foreign_key: { to_table: :users }
      t.references :seller, null: false, foreign_key: { to_table: :users }
      t.integer :amount_cents, null: false
      t.string :currency, null: false, default: "USD"
      t.string :status, null: false, default: "pending_payment"
      t.string :paypal_order_id
      t.string :paypal_capture_id
      t.text :buyer_notes
      t.text :shipping_notes
      t.datetime :paid_at
      t.datetime :tos_accepted_at

      t.timestamps
    end
    add_index :orders, :status
    add_index :orders, :paypal_order_id, unique: true
  end
end
