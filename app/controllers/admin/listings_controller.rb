module Admin
  class ListingsController < BaseController
    before_action :set_listing, only: %i[approve reject categorize feature unfeature rare unrare]

    def approve
      unless @listing.pending?
        redirect_to admin_root_path, alert: "That listing is not awaiting approval."
        return
      end

      @listing.approve!(category: params[:category])
      redirect_to admin_root_path, notice: "Approved “#{@listing.title}”. It’s live in the marketplace."
    rescue StandardError => e
      redirect_to admin_root_path, alert: e.message
    end

    def reject
      unless @listing.pending?
        redirect_to admin_root_path, alert: "That listing is not awaiting approval."
        return
      end

      @listing.reject!(reason: params[:reason].to_s.strip.presence)
      redirect_to admin_root_path, notice: "Rejected “#{@listing.title}”. Seller was notified."
    rescue StandardError => e
      redirect_to admin_root_path, alert: e.message
    end

    def categorize
      unless Listing::CATEGORIES.key?(params[:category].to_s)
        redirect_back_or_to listing_path(@listing), alert: "Pick a category."
        return
      end

      @listing.update!(category: params[:category])
      redirect_back_or_to listing_path(@listing), notice: "Category set to #{@listing.category_label}."
    end

    def feature
      @listing.feature!
      redirect_back_or_to listing_path(@listing), notice: "“#{@listing.title}” is now featured."
    rescue StandardError => e
      redirect_back_or_to listing_path(@listing), alert: e.message
    end

    def unfeature
      @listing.unfeature!
      redirect_back_or_to listing_path(@listing), notice: "“#{@listing.title}” is no longer featured."
    end

    def rare
      @listing.mark_rare!
      redirect_back_or_to listing_path(@listing), notice: "“#{@listing.title}” is now marked rare."
    end

    def unrare
      @listing.unmark_rare!
      redirect_back_or_to listing_path(@listing), notice: "“#{@listing.title}” is no longer rare."
    end

    private

    def set_listing
      @listing = Listing.from_param!(params[:id])
    end
  end
end
