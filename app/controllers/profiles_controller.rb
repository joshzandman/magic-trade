class ProfilesController < ApplicationController
  def show
    @user = Current.user
  end

  def edit
    @user = Current.user
  end

  def update
    @user = Current.user
    attrs = profile_params

    if ActiveModel::Type::Boolean.new.cast(params.dig(:user, :accept_tos))
      attrs = attrs.merge(tos_accepted_at: Time.current)
    end

    if @user.update(attrs)
      notice = if @user.paypal_email.present?
        "Profile saved. Buyers will pay your PayPal: #{@user.paypal_email}."
      else
        "Profile saved. Add a PayPal email before publishing listings."
      end
      redirect_to profile_path, notice: notice
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private

  def profile_params
    params.require(:user).permit(:first_name, :last_name, :paypal_email)
  end
end
