class AddShippingCentsToListingsAndOrders < ActiveRecord::Migration[8.1]
  def change
    add_column :listings, :shipping_cents, :integer, null: false, default: 0
    add_column :orders, :shipping_cents, :integer, null: false, default: 0
  end
end
