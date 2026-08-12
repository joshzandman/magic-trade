class MyListingsController < ApplicationController
  def index
    # Active listings always first; then newest within each group.
    @listings = Current.user.listings
      .order(
        Arel.sql("CASE WHEN status = 'active' THEN 0 ELSE 1 END"),
        created_at: :desc
      )
  end
end
