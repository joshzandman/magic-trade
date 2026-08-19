class AddReviewRequestedAtToOrders < ActiveRecord::Migration[8.1]
  def change
    add_column :orders, :review_requested_at, :datetime
  end
end
