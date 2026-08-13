class CreateSupportThreadsAndMessages < ActiveRecord::Migration[8.1]
  def change
    create_table :support_threads do |t|
      t.references :user, null: false, foreign_key: true, index: { unique: true }
      t.string :status, null: false, default: "open"
      t.datetime :last_message_at
      t.datetime :user_last_read_at
      t.datetime :admin_last_read_at
      t.datetime :resolved_at
      t.references :resolved_by, foreign_key: { to_table: :users }

      t.timestamps
    end

    add_index :support_threads, :status
    add_index :support_threads, :last_message_at

    create_table :support_messages do |t|
      t.references :support_thread, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.text :body, null: false

      t.timestamps
    end

    add_index :support_messages, [ :support_thread_id, :created_at ]
  end
end
