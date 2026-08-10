class ListingsController < ApplicationController
  allow_unauthenticated_access only: %i[index show]
  before_action :set_listing, only: %i[show edit update destroy]
  before_action :require_owner!, only: %i[edit update destroy]

  def index
    @sort = Listing::SORTS.key?(params[:sort].to_s) ? params[:sort].to_s : "latest"
    @listings = Listing.active.sorted_by(@sort)
  end

  def show
    if authenticated?
      @wishlist_item = Current.user.wishlist_items.find_by(listing: @listing)
      @follow = Current.user.active_follows.find_by(followed: @listing.user) unless @listing.owned_by?(Current.user)
    end
  end

  def new
    @listing = Current.user.listings.build(condition: "good", currency: "USD", status: "draft")
  end

  def create
    @listing = Current.user.listings.build(listing_attributes)
    assign_status!(@listing)

    if @listing.errors.any?
      render :new, status: :unprocessable_entity
    elsif @listing.save
      attach_photos!(@listing)
      redirect_to @listing, notice: listing_notice(@listing)
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    was_active = @listing.active?
    @listing.assign_attributes(listing_attributes)
    assign_status!(@listing)

    if @listing.errors.any?
      render :edit, status: :unprocessable_entity
    elsif @listing.save
      attach_photos!(@listing)
      redirect_to @listing, notice: listing_notice(@listing)
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @listing.update!(status: "removed")
    redirect_to listings_path, notice: "Listing removed."
  end

  private

  def set_listing
    @listing = Listing.find(params[:id])
  end

  def require_owner!
    return if @listing.owned_by?(Current.user) || Current.user&.admin?

    redirect_to listings_path, alert: "Not allowed."
  end

  def listing_attributes
    params.require(:listing).permit(:title, :description, :condition, :price_dollars)
  end

  def assign_status!(listing)
    if publishing?
      unless Current.user.can_sell?
        listing.errors.add(:base, "Add your PayPal email and accept the Terms in your profile before publishing.")
        return
      end
      unless tos_accepted?
        listing.errors.add(:base, "You must accept the seller terms to publish.")
        return
      end
      listing.status = "active"
    elsif listing.new_record?
      listing.status = "draft"
    end
  end

  def publishing?
    ActiveModel::Type::Boolean.new.cast(params.dig(:listing, :publish))
  end

  def tos_accepted?
    ActiveModel::Type::Boolean.new.cast(params.dig(:listing, :tos_accepted))
  end

  def attach_photos!(listing)
    photos = Array(params.dig(:listing, :photos)).reject(&:blank?)
    listing.photos.attach(photos) if photos.any?
  end

  def listing_notice(listing)
    listing.active? ? "Listing published." : "Draft saved."
  end
end
