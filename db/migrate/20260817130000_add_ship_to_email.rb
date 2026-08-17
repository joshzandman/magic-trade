# frozen_string_literal: true

class AddShipToEmail < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :ship_to_email, :string
    add_column :orders, :ship_to_email, :string
  end
end
