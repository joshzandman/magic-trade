class CreateVisits < ActiveRecord::Migration[8.1]
  def change
    create_table :visits do |t|
      t.string :kind, null: false
      t.integer :user_id
      t.string :visitor_key, null: false
      t.date :visited_on, null: false
      t.datetime :created_at, null: false
      t.datetime :updated_at, null: false
      t.index [ :visited_on ]
      t.index [ :visitor_key, :visited_on ], unique: true
      t.index [ :user_id ]
    end

    add_foreign_key :visits, :users
  end
end
