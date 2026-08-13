class CreateLiveEventsAndPresences < ActiveRecord::Migration[8.1]
  def change
    create_table :live_events do |t|
      t.integer :actor_id
      t.string :body
      t.string :kind, null: false
      t.string :title, null: false
      t.string :url
      t.datetime :created_at, null: false
      t.datetime :updated_at, null: false
      t.index [ :created_at ]
      t.index [ :kind ]
      t.index [ :actor_id ]
    end

    create_table :presences do |t|
      t.string :path
      t.datetime :seen_at, null: false
      t.datetime :created_at, null: false
      t.datetime :updated_at, null: false
      t.integer :user_id, null: false
      t.index [ :user_id ], unique: true
      t.index [ :seen_at ]
    end

    add_foreign_key :live_events, :users, column: :actor_id
    add_foreign_key :presences, :users
  end
end
