# frozen_string_literal: true

class AddShipToAddresses < ActiveRecord::Migration[8.1]
  def change
    change_table :users, bulk: true do |t|
      t.string :ship_to_name
      t.string :ship_to_line1
      t.string :ship_to_line2
      t.string :ship_to_city
      t.string :ship_to_state
      t.string :ship_to_postal_code
      t.string :ship_to_phone
    end

    change_table :orders, bulk: true do |t|
      t.string :ship_to_name
      t.string :ship_to_line1
      t.string :ship_to_line2
      t.string :ship_to_city
      t.string :ship_to_state
      t.string :ship_to_postal_code
      t.string :ship_to_phone
    end
  end
end
