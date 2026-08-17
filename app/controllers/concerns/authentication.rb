module Authentication
  extend ActiveSupport::Concern

  included do
    before_action :require_authentication
    helper_method :authenticated?, :impersonating?
  end

  class_methods do
    def allow_unauthenticated_access(**options)
      skip_before_action :require_authentication, **options
    end
  end

  private
    def authenticated?
      resume_session
    end

    def require_authentication
      resume_session || request_authentication
    end

    def resume_session
      Current.session ||= find_session_by_cookie
      recover_impersonator_if_needed
      return unless Current.session

      if Current.session.user&.inactive? && !impersonating?
        terminate_session
        return
      end

      Current.session
    end

    def find_session_by_cookie
      Session.find_by(id: cookies.signed[:session_id]) if cookies.signed[:session_id]
    end

    def request_authentication
      session[:return_to_after_authenticating] = request.url
      redirect_to new_session_path
    end

    def store_listing_return_to
      path = sanitize_internal_path(params[:return_to].presence)
      path ||= sanitize_internal_path(request.referer) if session[:return_to_after_authenticating].blank?
      return unless listing_show_return_path?(path)

      session[:return_to_after_authenticating] = path
    end

    def after_authentication_url
      listing = sanitize_internal_path(params[:return_to])
      stored = session.delete(:return_to_after_authenticating)
      return listing if listing_show_return_path?(listing)

      stored || root_url
    end

    def start_new_session_for(user)
      user.sessions.create!(user_agent: request.user_agent, ip_address: request.remote_ip).tap do |session|
        Current.session = session
        cookies.signed.permanent[:session_id] = session_cookie_options.merge(value: session.id)
      end
    end

    def terminate_session
      Current.session&.destroy
      Current.session = nil
      cookies.delete(:session_id, session_cookie_options)
    end

    def session_cookie_options
      { httponly: true, same_site: :lax, secure: Rails.env.production? }
    end

    def impersonating?
      session[:impersonator_session_id].present? && Current.session.present?
    end

    def start_impersonating(user)
      raise ArgumentError, "Already viewing as another user" if impersonating?
      raise ArgumentError, "Not signed in" if Current.session.blank?

      session[:impersonator_session_id] = Current.session.id
      start_new_session_for(user)
    end

    def stop_impersonating
      impersonator = Session.find_by(id: session.delete(:impersonator_session_id))
      Current.session&.destroy
      Current.session = nil

      if impersonator&.user&.admin? && !impersonator.user.banned?
        Current.session = impersonator
        cookies.signed.permanent[:session_id] = session_cookie_options.merge(value: impersonator.id)
      else
        cookies.delete(:session_id, session_cookie_options)
      end
    end

    def recover_impersonator_if_needed
      return if Current.session.present?
      return if session[:impersonator_session_id].blank?

      impersonator = Session.find_by(id: session.delete(:impersonator_session_id))
      return unless impersonator&.user&.admin? && !impersonator.user.banned?

      Current.session = impersonator
      cookies.signed.permanent[:session_id] = session_cookie_options.merge(value: impersonator.id)
    end
end
