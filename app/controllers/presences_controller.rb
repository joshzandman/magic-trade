class PresencesController < ApplicationController
  allow_unauthenticated_access
  rate_limit to: 12, within: 1.minute, only: :create, with: -> { head :too_many_requests }

  BOT = /bot|crawl|spider|slurp|facebookexternalhit|preview|wget|curl/i

  def create
    return head :no_content if bot?

    place = Geo::PlaceLookup.for(request)
    country = place[:country_code] || Geo::CountryLookup.code_for(request)
    country ||= Current.user.country_code if authenticated?
    region = place[:region_code].presence || place[:region]
    if authenticated?
      Presence.heartbeat!(
        user: Current.user,
        path: params[:path],
        country_code: country,
        city: place[:city],
        region: region
      )
    else
      Presence.heartbeat!(
        guest_token: guest_token,
        path: params[:path],
        country_code: country,
        city: place[:city],
        region: region
      )
    end

    head :no_content
  end

  private

  def bot?
    request.user_agent.to_s.match?(BOT)
  end

  def guest_token
    existing = cookies.signed[:guest_token].to_s
    return existing if existing.present?

    token = SecureRandom.uuid
    cookies.signed[:guest_token] = {
      value: token,
      httponly: true,
      same_site: :lax,
      secure: Rails.env.production?,
      expires: 1.day.from_now
    }
    token
  end
end
