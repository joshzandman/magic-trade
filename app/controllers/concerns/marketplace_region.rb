# frozen_string_literal: true

module MarketplaceRegion
  extend ActiveSupport::Concern

  included do
    helper_method :marketplace_region_allowed?, :request_country_code, :preferred_ship_to, :locked_ship_to
  end

  private

  def request_country_code
    @request_country_code ||= Geo::CountryLookup.code_for(request)
  end

  def locked_ship_to
    return unless Current.user && Geo::Restriction.allowed_country?(Current.user.country_code)

    Listing.normalize_ship_to(Current.user.country_code)
  end

  def preferred_ship_to
    locked_ship_to || Listing.normalize_ship_to(request_country_code)
  end

  def marketplace_region_allowed?
    return true if Current.user&.admin?

    Geo::Restriction.allowed?(country_code: request_country_code)
  end

  def require_marketplace_region!(intent)
    return if marketplace_region_allowed?

    message = Geo::Restriction.message_for(intent)
    if request.get? || request.head?
      @region_intent = intent
      render template: "shared/region_unavailable", status: :forbidden
    else
      redirect_back_to fallback_for_region_block(intent), alert: message
    end
  end

  def fallback_for_region_block(intent)
    return listing_path(@listing) if defined?(@listing) && @listing.present?
    return offer_path(@offer) if defined?(@offer) && @offer.present?

    case intent.to_sym
    when :signup then root_path
    else listings_path
    end
  end
end
