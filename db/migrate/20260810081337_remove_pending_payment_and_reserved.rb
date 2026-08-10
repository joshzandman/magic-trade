class RemovePendingPaymentAndReserved < ActiveRecord::Migration[8.0]
  def up
    # Orders: pending_payment → open
    execute "UPDATE orders SET status = 'open' WHERE status = 'pending_payment'"

    # Listings: reserved → active (no hold while someone checks out)
    execute "UPDATE listings SET status = 'active' WHERE status = 'reserved'"

    change_column_default :orders, :status, from: "pending_payment", to: "open"
  end

  def down
    change_column_default :orders, :status, from: "open", to: "pending_payment"
    execute "UPDATE orders SET status = 'pending_payment' WHERE status = 'open'"
  end
end
