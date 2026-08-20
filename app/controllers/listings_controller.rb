class ListingsController < ApplicationController
  include ListingOwnership

  allow_unauthenticated_access only: %i[index show]
  before_action :set_listing, only: %i[show edit update destroy]
  before_action :require_listing_owner!, only: %i[edit update destroy]
  before_action :require_public_or_privileged!, only: :show
  before_action :block_edit_if_sold!, only: %i[edit update]
  before_action :redirect_legacy_listing_id, only: %i[show edit]
  before_action -> { require_marketplace_region!(:sell) }, only: %i[new create edit update destroy]

  def index
    @sort = remembered_listings_sort
    @category = remembered_listings_category
    scope = Listing.active.in_category(@category).sorted_by(@sort)
    @page = [ params[:page].to_i, 1 ].max
    @total_count = scope.except(:order).count
    @total_pages = [ (@total_count.to_f / Listing::BROWSE_PER_PAGE).ceil, 1 ].max
    @page = @total_pages if @page > @total_pages
    @listings = scope.includes(:user).offset((@page - 1) * Listing::BROWSE_PER_PAGE).limit(Listing::BROWSE_PER_PAGE)
  end

  def show
    @public_preview = authenticated? && @listing.owned_by?(Current.user) && params[:preview].to_s == "1"

    if authenticated? && !@public_preview
      @wishlist_item = Current.user.wishlist_items.find_by(listing: @listing)
      @follow = Current.user.active_follows.find_by(followed: @listing.user) unless @listing.owned_by?(Current.user)
      unless @listing.owned_by?(Current.user)
        @open_offer = Offer.open_for(listing: @listing, buyer: Current.user)
      end
    end

    record_listing_view
  end

  # In-memory form only — nothing is written until Save draft / Publish.
  def new
    # Clean up abandoned blank shells from the previous draft-on-GET workflow.
    Listing.purge_empty_drafts_for!(Current.user)

    @listing = Current.user.listings.new(
      condition: nil,
      currency: "USD",
      status: "draft",
      offers_enabled: false
    )
  end

  def create
    @listing = Current.user.listings.build(listing_attributes)
    @listing.status = "draft"
    # Attach first so publish checks can see photos on the in-memory record.
    @listing.attach_photos_within_limit!(incoming_photos)
    assign_status!(@listing)

    if @listing.errors.any?
      render :new, status: :unprocessable_entity
    elsif @listing.save
      apply_photo_order!(@listing)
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

    if @listing.errors.any?
      render :edit, status: :unprocessable_entity
    elsif @listing.save
      apply_photo_order!(@listing)
      redirect_to listing_path(@listing), notice: listing_notice(@listing)
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    unless @listing.removable?
      redirect_back_to listing_path(@listing), alert: "Sold listings can’t be removed. They stay on record for admin."
      return
    end

    @listing.soft_remove!
    dest = return_to_location(my_listings_path)
    dest = my_listings_path if returning_to_listing?(dest, @listing)
    redirect_to dest, notice: "Listing removed. It’s hidden from the marketplace but kept for admin records."
  end

  private

  def set_listing
    @listing = Listing.from_param!(params[:id])
  end

  def record_listing_view
    return unless request.get? || request.head?

    @listing.record_view!(viewer: Current.user, visitor_key: listing_viewer_key)
  end

  def listing_viewer_key
    return "u:#{Current.user.id}" if Current.user

    session.id.to_s.presence || request.remote_ip
  end

  def remembered_listings_sort
    requested = params[:sort].to_s
    if Listing::SORTS.key?(requested)
      session[:listings_sort] = requested
      return requested
    end

    session.delete(:listings_sort)
    "latest"
  end

  def remembered_listings_category
    requested = params[:category].to_s
    return if requested.blank? || requested == "all"
    return unless Listing::CATEGORIES.key?(requested)

    requested
  end

  def redirect_legacy_listing_id
    return unless request.get? || request.head?
    return unless params[:id].to_s.match?(/\A\d+\z/)
    return if @listing.slug.blank?

    location = if action_name == "edit"
      edit_listing_path(@listing, request.query_parameters)
    else
      listing_path(@listing, request.query_parameters)
    end
    redirect_to location, status: :moved_permanently
  end

  def require_public_or_privileged!
    # show allows guests, so load session explicitly before privilege checks
    resume_session

    return if @listing.publicly_viewable?
    return if Current.user&.admin?
    return if @listing.owned_by?(Current.user)

    redirect_to listings_path, alert: "That listing is no longer available."
  end

  def block_edit_if_sold!
    return if Current.user&.admin?
    return unless @listing.purchased?

    redirect_to listing_path(@listing), alert: "Sold listings can’t be edited or removed."
  end

  def listing_attributes
    params.require(:listing).permit(
      :title, :created_by, :description, :demo_video_url, :condition, :includes_instructions, :price_dollars,
      :shipping_dollars, :free_shipping,
      :offers_enabled, :offer_min_dollars
    )
  end

  def assign_status!(listing)
    return if listing.sold?

    if publishing?
      if Current.user.inactive?
        listing.errors.add(:base, "This account is no longer active.")
        return
      end
      unless Current.user.can_sell?
        listing.errors.add(:base, "Add your PayPal email in your profile before publishing.")
        return
      end
      if requires_tos_acceptance?(listing) && !tos_accepted?
        listing.errors.add(:base, "You must accept the seller terms to publish.")
        return
      end
      if listing.photos.attachments.empty?
        listing.errors.add(:photos, "must include at least one photo")
        return
      end
      if listing.title.blank?
        listing.errors.add(:title, "can't be blank")
        return
      end
      if listing.price_cents.blank?
        listing.errors.add(:price_dollars, "can't be blank")
        return
      end
      return if listing.sold?
      # First successful publish stamps seller Terms on the account.
      if tos_accepted? && Current.user.tos_accepted_at.blank?
        Current.user.update_column(:tos_accepted_at, Time.current)
      end
      # Already-live listings stay live. Admins publish immediately; everyone else waits for approval.
      listing.status = listing.active? || Current.user.admin? ? "active" : "pending"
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

  # New listings always require the checkbox. Edits skip it after the first accept.
  def requires_tos_acceptance?(listing)
    return false if listing.persisted? && Current.user&.tos_accepted_at.present?
    return true if listing.new_record?

    listing.will_save_change_to_title? || listing.will_save_change_to_description?
  end

  def incoming_photos
    Array(params.dig(:listing, :photos)).reject(&:blank?)
  end

  def apply_photo_order!(listing)
    order = params.dig(:listing, :photos_order)
    return if order.blank?

    listing.apply_photo_order!(order)
  end

  def listing_notice(listing)
    if listing.draft?
      "Draft saved."
    elsif listing.pending?
      "Submitted for admin approval. It will go live once approved."
    elsif listing.previously_new_record? || listing.saved_change_to_status?
      "Listing published."
    else
      "Listing updated."
    end
  end
end
