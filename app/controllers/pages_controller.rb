class PagesController < ApplicationController
  allow_unauthenticated_access

  def home
    @listings = Listing.active.featured_first.newest.limit(12)
    @total_traded_cents = Order.total_paid_cents
    @paid_orders_count = Order.paid.count
  end

  def terms
  end

  def privacy
  end

  def how_it_works
  end
end
