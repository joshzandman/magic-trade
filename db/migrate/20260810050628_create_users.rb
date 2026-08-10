class CreateUsers < ActiveRecord::Migration[8.0]
  def change
    create_table :users do |t|
      t.string :email_address, null: false
      t.string :password_digest, null: false
      t.string :name
      t.string :role, null: false, default: "member"
      t.string :paypal_email
      t.string :shopify_credit_email
      t.datetime :tos_accepted_at
      t.integer :completed_sales_count, null: false, default: 0

      t.timestamps
    end
    add_index :users, :email_address, unique: true
  end
end
