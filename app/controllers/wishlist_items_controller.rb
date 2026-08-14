class WishlistItemsController < ApplicationController
  def index
    @wishlist_items = Current.user.wishlist_items.includes(listing: [ :user, photos_attachments: :blob ]).order(created_at: :desc)
  end

  def create
    listing = Listing.from_param!(params[:listing_id])
    item = Current.user.wishlist_items.find_or_initialize_by(listing: listing)

    if item.persisted? || item.save
      redirect_back fallback_location: listing_path(listing), notice: "Added to wishlist."
    else
      redirect_back fallback_location: listing_path(listing), alert: item.errors.full_messages.to_sentence
    end
  end

  def destroy
    item = Current.user.wishlist_items.find(params[:id])
    listing = item.listing
    item.destroy!
    redirect_back fallback_location: wishlist_items_path, notice: "Removed from wishlist."
  end
end
