class SessionsController < ApplicationController
  allow_unauthenticated_access only: %i[ new create ]
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to new_session_url(auth_return_to_params), alert: "Try again later." }
  before_action :store_listing_return_to, only: %i[new create]

  def new
  end

  def create
    if user = User.authenticate_by(params.permit(:email_address, :password))
      if user.inactive?
        redirect_to new_session_path(auth_return_to_params), alert: "This account is no longer active."
      else
        start_new_session_for user
        redirect_to after_authentication_url
      end
    else
      redirect_to new_session_path(auth_return_to_params), alert: "Try another email address or password."
    end
  end

  def destroy
    if impersonating?
      name = Current.user.display_name
      stop_impersonating
      redirect_to admin_root_path, notice: "Stopped viewing as #{name}."
    else
      terminate_session
      redirect_to root_path
    end
  end
end
