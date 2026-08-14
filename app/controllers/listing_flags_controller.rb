class ListingFlagsController < ApplicationController
  before_action :set_listing

  def create
    if @listing.owned_by?(Current.user)
      redirect_to @listing, alert: "You can’t flag your own listing."
      return
    end

    flag = @listing.listing_flags.build(note: flag_params[:note], user: Current.user)

    if flag.save
      redirect_to @listing, notice: "Thanks — admins have been notified."
    else
      redirect_to @listing, alert: flag.errors.full_messages.to_sentence.presence || "Couldn’t submit flag."
    end
  end

  private

  def set_listing
    @listing = Listing.from_param!(params[:listing_id])
  end

  def flag_params
    params.require(:listing_flag).permit(:note)
  end
end
