# frozen_string_literal: true

class DeleteOpenOrders < ActiveRecord::Migration[8.1]
  def up
    execute "DELETE FROM orders WHERE status = 'open'"
  end

  def down
    # Abandoned PayPal checkouts are no longer stored.
  end
end
