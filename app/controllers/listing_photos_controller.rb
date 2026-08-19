class ListingPhotosController < ApplicationController
  include ListingOwnership

  before_action :set_listing
  before_action :require_listing_owner!
  before_action :block_if_sold!
  before_action -> { require_marketplace_region!(:sell) }

  def create
    files = Array(params[:photos]).reject(&:blank?)
    if files.empty?
      respond_photos_panel(error: "Choose at least one photo.", alert: "Choose at least one photo.", status: :unprocessable_entity)
      return
    end

    # Clear stale errors from a prior over-limit attempt before attaching.
    @listing.errors.clear
    attached = @listing.attach_photos_within_limit!(files)
    @listing.reload

    if !attached
      error = @listing.errors[:photos].to_sentence.presence || "Could not upload photos."
      respond_photos_panel(error: error, alert: error, status: :unprocessable_entity)
      return
    end

    # Over-limit trims extras but still attaches what fits — show soft warning, keep success UI.
    respond_photos_panel(
      error: @listing.errors[:photos].presence&.to_sentence,
      notice: "Photo uploaded."
    )
  end

  def destroy
    attachment = @listing.photos.attachments.find(params[:id])

    if @listing.photos.attachments.count <= 1 && !@listing.draft?
      respond_photos_panel(
        error: "At least one photo is required.",
        alert: "At least one photo is required.",
        status: :unprocessable_entity
      )
      return
    end

    unless @listing.remove_photos_by_ids!([ attachment.id ])
      error = @listing.errors[:photos].to_sentence.presence || "Could not remove photo."
      respond_photos_panel(error: error, alert: error, status: :unprocessable_entity)
      return
    end

    @listing.reload
    respond_photos_panel(notice: "Photo removed.")
  end

  private

  def set_listing
    @listing = Listing.from_param!(params[:listing_id])
  end

  def block_if_sold!
    return if Current.user&.admin?
    return unless @listing.purchased?

    redirect_to listing_path(@listing), alert: "Sold listings can’t be edited or removed."
  end

  def respond_photos_panel(error: nil, alert: nil, notice: nil, status: :ok)
    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: turbo_stream.replace(
          "listing_photos_panel",
          partial: "listings/photos_panel",
          locals: { listing: @listing, error: error }
        ), status: status
      end
      format.html do
        if status == :unprocessable_entity
          redirect_to edit_listing_path(@listing), alert: alert.presence || error
        else
          redirect_to edit_listing_path(@listing), notice: notice
        end
      end
      format.any do
        # Fetch/XHR without a recognized format still gets a panel refresh when possible.
        if request.accept.to_s.include?("turbo-stream")
          render turbo_stream: turbo_stream.replace(
            "listing_photos_panel",
            partial: "listings/photos_panel",
            locals: { listing: @listing, error: error }
          ), status: status
        else
          redirect_to edit_listing_path(@listing),
                      status == :unprocessable_entity ? { alert: alert.presence || error } : { notice: notice }
        end
      end
    end
  end
end
