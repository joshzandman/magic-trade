class AddPublishedAtToListings < ActiveRecord::Migration[8.1]
  def change
    add_column :listings, :published_at, :datetime
    add_index :listings, :published_at

    reversible do |dir|
      dir.up do
        execute <<~SQL.squish
          UPDATE listings
          SET published_at = created_at
          WHERE status IN ('active', 'sold')
            AND published_at IS NULL
        SQL
      end
    end
  end
end
