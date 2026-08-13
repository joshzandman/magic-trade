class PasswordsController < ApplicationController
  allow_unauthenticated_access
  before_action :set_user_by_token, only: %i[edit update]

  def new
  end

  def create
    if (user = User.find_by(email_address: params[:email_address].to_s.strip.downcase)) && !user.inactive?
      PasswordsMailer.reset(user).deliver_later
    end

    # Always the same response so we don't reveal whether an email is registered.
    redirect_to new_session_path,
      notice: "If that email is on MagicShire, password reset instructions are on the way."
  end

  def edit
  end

  def update
    if @user.update(password_params)
      # Force a fresh sign-in with the new password.
      redirect_to new_session_path, notice: "Password updated. Sign in with your new password."
    else
      redirect_to edit_password_path(params[:token]),
        alert: @user.errors.full_messages.to_sentence.presence || "Passwords did not match."
    end
  end

  private

  def set_user_by_token
    @user = User.find_by_password_reset_token!(params[:token])
    if @user.inactive?
      redirect_to new_session_path, alert: "This account is no longer active."
    end
  rescue ActiveSupport::MessageVerifier::InvalidSignature, ActiveRecord::RecordNotFound
    redirect_to new_password_path, alert: "Password reset link is invalid or has expired."
  end

  def password_params
    params.permit(:password, :password_confirmation)
  end
end
