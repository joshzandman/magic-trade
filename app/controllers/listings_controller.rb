class ListingsController < ApplicationController
  allow_unauthenticated_access only: %i[index show]
  before_action :set_listing, only: %i[show edit update destroy]
  before_action :require_owner!, only: %i[edit update destroy]
  before_action :require_public_or_privileged!, only: :show
  before_action :block_edit_if_sold!, only: %i[edit update]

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
    attach_photos!(@listing)

    if @listing.errors.any?
      render :new, status: :unprocessable_entity
    elsif @listing.save
      redirect_to @listing, notice: listing_notice(@listing)
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    @listing.assign_attributes(listing_attributes)
    assign_status!(@listing)
    attach_photos!(@listing)

    if @listing.errors.any?
      render :edit, status: :unprocessable_entity
    elsif @listing.save
      apply_photo_order!(@listing)
      redirect_to @listing, notice: listing_notice(@listing)
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    unless @listing.removable?
      redirect_to edit_listing_path(@listing), alert: "Sold listings can’t be removed. They stay on record for admin."
      return
    end

    @listing.soft_remove!
    redirect_to listings_path, notice: "Listing removed. It’s hidden from the marketplace but kept for admin records."
  end

  private

  def set_listing
    @listing = Listing.find(params[:id])
  end

  def require_owner!
    return if @listing.owned_by?(Current.user) || Current.user&.admin?

    redirect_to listings_path, alert: "Not allowed."
  end

  def require_public_or_privileged!
    # show allows guests, so load session explicitly before privilege checks
    resume_session

    return if @listing.publicly_visible?
    return if Current.user&.admin?
    return if @listing.owned_by?(Current.user) && !@listing.sold?

    # Sold/removed listings are hidden from public marketplace pages
    redirect_to listings_path, alert: "That listing is no longer available."
  end

  def block_edit_if_sold!
    return unless @listing.purchased?
    return if Current.user&.admin?

    redirect_to listings_path, alert: "Sold listings can’t be edited or removed."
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
      if requires_tos_acceptance?(listing) && !tos_accepted?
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

  # ToS checkbox is only required when creating, or when title/description change on edit.
  def requires_tos_acceptance?(listing)
    return true if listing.new_record?

    listing.will_save_change_to_title? || listing.will_save_change_to_description?
  end

  def incoming_photos
    Array(params.dig(:listing, :photos)).reject(&:blank?)
  end

  def attach_photos!(listing)
    files = incoming_photos
    return if files.empty?

    slots = Listing::MAX_PHOTOS - listing.photos.attachments.size
    if slots <= 0
      listing.errors.add(:photos, "can have at most #{Listing::MAX_PHOTOS} photos")
      return
    end

    if files.size > slots
      listing.errors.add(:photos, "can have at most #{Listing::MAX_PHOTOS} photos (#{slots} slot#{'s' if slots != 1} left)")
      files = files.first(slots)
    end

    listing.photos.attach(files)
  end

  def apply_photo_order!(listing)
    order = params.dig(:listing, :photos_order)
    return if order.blank?

    listing.apply_photo_order!(order)
  end

  def listing_notice(listing)
    listing.active? ? "Listing published." : "Draft saved."
  end
end
