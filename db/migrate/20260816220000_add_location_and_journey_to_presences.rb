class AddLocationAndJourneyToPresences < ActiveRecord::Migration[8.1]
  def change
    add_column :presences, :country_code, :string
    add_column :presences, :journey, :json, null: false, default: []
  end
end
