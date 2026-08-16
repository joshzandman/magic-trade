class MyListingsController < ApplicationController
  FILTERS = %w[live pending drafts sold removed].freeze

  def index
    @filter = FILTERS.include?(params[:filter].to_s) ? params[:filter].to_s : "live"
    @q = params[:q].to_s.strip

    scope = Current.user.listings
    scope = case @filter
    when "live" then scope.active
    when "pending" then scope.pending
    when "drafts" then scope.where(status: "draft")
    when "sold" then scope.sold
    when "removed" then scope.where(status: "removed")
    else scope.active
    end

    if @q.present?
      like = "%#{Listing.sanitize_sql_like(@q.downcase)}%"
      scope = scope.where("LOWER(title) LIKE ?", like)
    end

    @listings = scope.order(updated_at: :desc)
    counts = Current.user.listings.group(:status).count
    @counts = {
      live: counts["active"].to_i,
      pending: counts["pending"].to_i,
      drafts: counts["draft"].to_i,
      sold: counts["sold"].to_i,
      removed: counts["removed"].to_i
    }
  end
end
