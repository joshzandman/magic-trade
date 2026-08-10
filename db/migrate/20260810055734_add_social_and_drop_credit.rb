class AddSocialAndDropCredit < ActiveRecord::Migration[8.0]
  def change
    create_table :wishlist_items do |t|
      t.references :user, null: false, foreign_key: true
      t.references :listing, null: false, foreign_key: true
      t.timestamps
    end
    add_index :wishlist_items, [ :user_id, :listing_id ], unique: true

    create_table :follows do |t|
      t.references :follower, null: false, foreign_key: { to_table: :users }
      t.references :followed, null: false, foreign_key: { to_table: :users }
      t.timestamps
    end
    add_index :follows, [ :follower_id, :followed_id ], unique: true

    create_table :notifications do |t|
      t.references :user, null: false, foreign_key: true
      t.references :actor, foreign_key: { to_table: :users }
      t.string :kind, null: false
      t.string :title, null: false
      t.text :body
      t.string :url
      t.string :notifiable_type
      t.bigint :notifiable_id
      t.datetime :read_at
      t.timestamps
    end
    add_index :notifications, [ :user_id, :created_at ]
    add_index :notifications, [ :notifiable_type, :notifiable_id ]
    add_index :notifications, [ :user_id, :read_at ]

    # Store credit removed from product — column kept nullable for existing rows but unused
    change_column_null :users, :shopify_credit_email, true if column_exists?(:users, :shopify_credit_email)
  end
end
