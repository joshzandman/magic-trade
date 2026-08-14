class ProfilesController < ApplicationController
  before_action :set_profile_user, only: %i[show update]

  def show
  end

  def edit
    redirect_to profile_path
  end

  def update
    attrs = profile_params

    if banner_upload = attrs.delete(:banner).presence
      if @user.attach_banner!(banner_upload)
        redirect_to profile_path, notice: "Banner photo updated."
      else
        flash.now[:alert] = @user.errors.full_messages.to_sentence
        render :show, status: :unprocessable_entity
      end
      return
    end

    if ActiveModel::Type::Boolean.new.cast(attrs.delete(:remove_banner))
      @user.remove_custom_banner!
      redirect_to profile_path, notice: "Custom banner removed. Showing a dark abstract background again."
      return
    end

    if ActiveModel::Type::Boolean.new.cast(attrs.delete(:refresh_banner))
      unless @user.can_refresh_unsplash_banner?
        wait = helpers.distance_of_time_in_words(Time.current, @user.unsplash_refresh_available_at)
        redirect_to profile_path, alert: "You can pick a new background in #{wait}."
        return
      end

      Unsplash::RandomSunset.assign!(@user, force: true)
      @user.mark_unsplash_banner_refreshed!
      redirect_to profile_path, notice: "New dark abstract background applied."
      return
    end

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

  def set_profile_user
    @user = Current.user
    @user.ensure_unsplash_banner!
  end

  def profile_params
    params.require(:user).permit(
      :first_name, :last_name, :public_name, :username, :email_address, :paypal_email,
      :banner, :remove_banner, :refresh_banner
    )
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
    elsif attrs.key?(:username)
      "Profile URL updated to /#{@user.username}."
    elsif attrs.key?(:public_name)
      if @user.public_name.present?
        "Display name updated. Listings will show “#{@user.public_name}”."
      else
        "Display name cleared. Listings will show your name."
      end
    elsif attrs.key?(:first_name) || attrs.key?(:last_name)
      "Name updated."
    else
      "Profile saved."
    end
  end
end
