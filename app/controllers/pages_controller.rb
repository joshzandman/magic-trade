class PagesController < ApplicationController
  allow_unauthenticated_access

  def home
    @listings = Listing.active.newest.limit(12)
  end

  def terms
  end

  def privacy
  end

  def how_it_works
  end
end
