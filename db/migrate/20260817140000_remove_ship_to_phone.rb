# frozen_string_literal: true

class RemoveShipToPhone < ActiveRecord::Migration[8.1]
  def change
    remove_column :users, :ship_to_phone, :string
    remove_column :orders, :ship_to_phone, :string
  end
end
