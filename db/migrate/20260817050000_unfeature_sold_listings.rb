# frozen_string_literal: true

class UnfeatureSoldListings < ActiveRecord::Migration[8.1]
  def up
    execute "UPDATE listings SET featured = FALSE, updated_at = CURRENT_TIMESTAMP WHERE status = 'sold' AND featured = TRUE"
  end

  def down
    # Featured state on sold listings is not restored.
  end
end
