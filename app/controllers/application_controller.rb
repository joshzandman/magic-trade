class ApplicationController < ActionController::Base
  include Authentication
  include MarketplaceRegion
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern, if: -> { !request.path.start_with?("/webhooks/") }

  before_action :redirect_to_canonical_host

  private

  # Keep users on APP_HOST (magicshire.com) so the session cookie set there is
  # sent on the way back from PayPal. The Render hostname is a second origin.
  def redirect_to_canonical_host
    canonical = AppConfig.canonical_host
    return if canonical.blank? || request.host == canonical
    return unless request.host.end_with?(".onrender.com")
    return if canonical.end_with?(".onrender.com")
    return unless request.get? || request.head?
    return if request.path == "/up" || request.path.start_with?("/webhooks/")

    redirect_to "#{AppConfig.app_host.chomp('/')}#{request.fullpath}",
                status: :moved_permanently,
                allow_other_host: true
  end

  # Prefer return_to / Referer so update and delete send you back where you were.
  def redirect_back_to(fallback, **options)
    redirect_to return_to_location(fallback), **options
  end

  def return_to_location(fallback)
    safe_return_path.presence || fallback
  end

  def safe_return_path
    sanitize_internal_path(params[:return_to].presence || request.referer)
  end

  def sanitize_internal_path(raw)
    return if raw.blank?

    uri = URI.parse(raw.to_s)
    path = if uri.host.blank?
      raw.to_s.start_with?("/") ? raw.to_s : nil
    elsif uri.host == request.host
      [ uri.path.presence || "/", uri.query.present? ? "?#{uri.query}" : nil ].join
    end
    return if path.blank? || path.start_with?("//")

    path
  rescue URI::InvalidURIError
    nil
  end

  def path_without_query(path)
    path.to_s.split("?", 2).first
  end

  def returning_to_listing?(path, listing)
    base = path_without_query(path)
    base == listing_path(listing) || base == edit_listing_path(listing)
  end

  def returning_to_offer?(path, offer)
    path_without_query(path) == offer_path(offer)
  end

  def listing_show_return_path?(path)
    return false if path.blank?

    recognized = Rails.application.routes.recognize_path(path_without_query(path), method: :get)
    recognized[:controller] == "listings" && recognized[:action] == "show"
  rescue ActionController::RoutingError
    false
  end

  def auth_return_to
    if controller_name == "listings" && action_name == "show" && @listing.present?
      listing_path(@listing)
    else
      path = sanitize_internal_path(params[:return_to].presence || session[:return_to_after_authenticating])
      path if listing_show_return_path?(path)
    end
  end

  def auth_return_to_params
    path = auth_return_to
    path.present? ? { return_to: path } : {}
  end
  helper_method :auth_return_to, :auth_return_to_params
end
