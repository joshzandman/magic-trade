class ListingPhotosController < ApplicationController
  include ListingOwnership

  before_action :set_listing
  before_action :require_listing_owner!

  def destroy
    attachment = @listing.photos.attachments.find(params[:id])

    if @listing.photos.attachments.count <= 1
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
    @listing = Listing.find(params[:listing_id])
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
          redirect_to edit_listing_path(@listing), alert: alert
        else
          redirect_to edit_listing_path(@listing), notice: notice
        end
      end
    end
  end
end
