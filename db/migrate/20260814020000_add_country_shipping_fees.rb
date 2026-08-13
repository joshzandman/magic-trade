class AddCountryShippingFees < ActiveRecord::Migration[8.1]
  def change
    add_column :listings, :shipping_us_cents, :integer, null: false, default: 0
    add_column :listings, :shipping_ca_cents, :integer, null: false, default: 0
    add_column :orders, :ship_to_country, :string

    reversible do |dir|
      dir.up do
        execute <<~SQL.squish
          UPDATE listings
          SET shipping_us_cents = shipping_cents,
              shipping_ca_cents = shipping_cents
        SQL
      end
    end
  end
end
