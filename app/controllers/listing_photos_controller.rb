class ListingPhotosController < ApplicationController
  before_action :set_listing
  before_action :require_owner!

  def destroy
    attachment = @listing.photos.attachments.find(params[:id])

    if @listing.photos.attachments.count <= 1
      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: turbo_stream.replace(
            "listing_photos_panel",
            partial: "listings/photos_panel",
            locals: { listing: @listing, error: "At least one photo is required." }
          ), status: :unprocessable_entity
        end
        format.html do
          redirect_to edit_listing_path(@listing), alert: "At least one photo is required."
        end
      end
      return
    end

    unless @listing.remove_photos_by_ids!([ attachment.id ])
      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: turbo_stream.replace(
            "listing_photos_panel",
            partial: "listings/photos_panel",
            locals: { listing: @listing.reload, error: @listing.errors[:photos].to_sentence.presence || "Could not remove photo." }
          ), status: :unprocessable_entity
        end
        format.html { redirect_to edit_listing_path(@listing), alert: @listing.errors[:photos].to_sentence }
      end
      return
    end

    @listing.reload

    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: turbo_stream.replace(
          "listing_photos_panel",
          partial: "listings/photos_panel",
          locals: { listing: @listing }
        )
      end
      format.html { redirect_to edit_listing_path(@listing), notice: "Photo removed." }
    end
  end

  private

  def set_listing
    @listing = Listing.find(params[:listing_id])
  end

  def require_owner!
    return if @listing.owned_by?(Current.user) || Current.user&.admin?

    redirect_to listings_path, alert: "Not allowed."
  end
end
