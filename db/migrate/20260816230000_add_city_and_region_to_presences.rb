class AddCityAndRegionToPresences < ActiveRecord::Migration[8.1]
  def change
    add_column :presences, :city, :string
    add_column :presences, :region, :string
  end
end
