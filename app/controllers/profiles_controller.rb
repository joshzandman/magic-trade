class ProfilesController < ApplicationController
  def show
    @user = Current.user
  end

  def edit
    redirect_to profile_path
  end

  def update
    @user = Current.user
    attrs = profile_params

    if ActiveModel::Type::Boolean.new.cast(params.dig(:user, :accept_tos))
      attrs = attrs.merge(tos_accepted_at: Time.current)
    end

    if @user.update(attrs)
      notice = field_notice(attrs)
      redirect_to profile_path, notice: notice
    else
      flash.now[:alert] = @user.errors.full_messages.to_sentence
      render :show, status: :unprocessable_entity
    end
  end

  def destroy
    if impersonating?
      redirect_to profile_path, alert: "Stop viewing as this user first."
      return
    end

    Users::DeleteAccount.call(user: Current.user, confirmation: params[:confirmation])
    terminate_session
    redirect_to root_path, notice: "Your account and data have been deleted."
  rescue Users::DeleteAccount::Error => e
    redirect_to profile_path, alert: e.message
  end

  private

  def profile_params
    params.require(:user).permit(:first_name, :last_name, :email_address, :paypal_email)
  end

  def field_notice(attrs)
    if attrs.key?(:paypal_email)
      if @user.paypal_email.present?
        "PayPal email updated. Buyers will pay: #{@user.paypal_email}."
      else
        "PayPal email cleared. Add one before publishing listings."
      end
    elsif attrs.key?(:email_address)
      "Account email updated."
    elsif attrs.key?(:first_name) || attrs.key?(:last_name)
      "Name updated."
    else
      "Profile saved."
    end
  end
end
