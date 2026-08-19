class PagesController < ApplicationController
  allow_unauthenticated_access

  def home
    @listings = Listing.active.featured_first.newest.limit(12)
    @sold_listings = Listing.recently_sold(limit: 8)
  end

  def terms
  end

  def privacy
  end

  def how_it_works
  end

  def robots
    expires_in 1.day, public: true
    render layout: false, content_type: "text/plain"
  end
end
