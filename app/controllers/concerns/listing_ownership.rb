module ListingOwnership
  extend ActiveSupport::Concern

  private

  def require_listing_owner!(listing = @listing)
    return if listing.owned_by?(Current.user) || Current.user&.admin?

    redirect_to listings_path, alert: "Not allowed."
  end
end
