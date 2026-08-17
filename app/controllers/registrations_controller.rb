class RegistrationsController < ApplicationController
  allow_unauthenticated_access
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to new_registration_path(auth_return_to_params), alert: "Try again later." }
  before_action :store_listing_return_to, only: %i[new create]
  before_action -> { require_marketplace_region!(:signup) }

  def new
    @user = User.new
  end

  def create
    @user = User.new(registration_params)
    @user.require_usa_confirmation = true
    @user.country_code = "US"

    if @user.save
      start_new_session_for @user
      LiveEvent.record!(
        kind: "signup",
        title: "#{@user.display_name} joined",
        body: @user.email_address,
        url: Rails.application.routes.url_helpers.admin_user_path(@user),
        actor: @user
      )
      redirect_to after_authentication_url, notice: "Welcome to MagicShire."
    else
      render :new, status: :unprocessable_entity
    end
  end

  private

  def registration_params
    params.require(:user).permit(
      :first_name, :last_name, :email_address, :paypal_email, :usa_confirmed,
      :password, :password_confirmation
    )
  end
end
