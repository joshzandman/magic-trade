class SearchesController < ApplicationController
  allow_unauthenticated_access

  def index
    @query = params[:q].to_s.strip
    @sort = Listing::SORTS.key?(params[:sort].to_s) ? params[:sort].to_s : "latest"
    @category = Listing::CATEGORIES.key?(params[:category].to_s) ? params[:category].to_s : nil
    @listings = if @query.present?
      Listing.search(@query).in_category(@category).sorted_by(@sort)
    else
      Listing.none
    end
  end

  def suggest
    @query = params[:q].to_s.strip
    @listings = if @query.length >= 2
      Listing.search(@query).newest.limit(6)
    else
      Listing.none
    end

    render layout: false
  end
end
