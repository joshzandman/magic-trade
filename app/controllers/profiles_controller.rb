class ProfilesController < ApplicationController
  before_action :set_profile_user, only: %i[show update]
  helper_method :banner_preview, :banner_preview_src

  def show
  end

  def edit
    redirect_to profile_path
  end

  def update
    attrs = profile_params

    if banner_upload = attrs.delete(:banner).presence
      blob = @user.build_banner_preview_blob(banner_upload)
      if blob
        replace_banner_preview!("upload", signed_id: blob.signed_id)
        redirect_to profile_path
      else
        flash.now[:alert] = @user.errors.full_messages.to_sentence
        render :show, status: :unprocessable_entity
      end
      return
    end

    if ActiveModel::Type::Boolean.new.cast(attrs.delete(:remove_banner))
      clear_banner_preview!
      @user.remove_custom_banner!
      redirect_to profile_path, notice: "Custom banner removed. Showing a dark abstract background again."
      return
    end

    if ActiveModel::Type::Boolean.new.cast(attrs.delete(:refresh_banner))
      unless @user.can_refresh_unsplash_banner?
        wait = @user.unsplash_refresh_seconds_remaining
        redirect_to profile_path, alert: "Select a new background in #{wait} seconds."
        return
      end

      photo = Unsplash::RandomSunset.pick!(@user)
      replace_banner_preview!("unsplash", photo: photo)
      @user.mark_unsplash_banner_refreshed!
      redirect_to profile_path
      return
    end

    if ActiveModel::Type::Boolean.new.cast(attrs.delete(:confirm_banner))
      if @user.apply_banner_preview!(banner_preview)
        kind = banner_preview["kind"]
        clear_banner_preview!
        notice = kind == "upload" ? "Banner photo updated." : "New dark abstract background applied."
        redirect_to profile_path, notice: notice
      else
        clear_banner_preview!
        redirect_to profile_path, alert: "That preview is no longer available. Try again."
      end
      return
    end

    if ActiveModel::Type::Boolean.new.cast(attrs.delete(:cancel_banner))
      clear_banner_preview!
      redirect_to profile_path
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
      :ship_to_name, :ship_to_line1, :ship_to_line2, :ship_to_city, :ship_to_state,
      :ship_to_postal_code, :ship_to_email,
      :banner, :remove_banner, :refresh_banner, :confirm_banner, :cancel_banner
    )
  end

  def banner_preview
    preview = session[:banner_preview]
    preview if preview.is_a?(Hash) && preview["kind"].present?
  end

  def banner_preview_src
    preview = banner_preview
    return unless preview

    case preview["kind"]
    when "upload"
      blob = ActiveStorage::Blob.find_signed(preview["signed_id"])
      blob
    when "unsplash"
      Unsplash::RandomSunset.resized_url(preview.dig("photo", "image_url"), width: 1600, height: 480)
    end
  rescue ActiveSupport::MessageVerifier::InvalidSignature, ActiveRecord::RecordNotFound
    nil
  end

  def replace_banner_preview!(kind, **attrs)
    clear_banner_preview!
    session[:banner_preview] = { "kind" => kind }.merge(attrs.deep_stringify_keys)
  end

  def clear_banner_preview!
    preview = session.delete(:banner_preview)
    return unless preview.is_a?(Hash) && preview["kind"] == "upload" && preview["signed_id"].present?

    blob = ActiveStorage::Blob.find_signed(preview["signed_id"])
    blob&.purge unless blob_attached_as_banner?(blob)
  rescue ActiveSupport::MessageVerifier::InvalidSignature, ActiveRecord::RecordNotFound
    nil
  end

  def blob_attached_as_banner?(blob)
    blob && @user.banner.attached? && @user.banner.blob.id == blob.id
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
    elsif attrs.keys.any? { |key| key.to_s.start_with?("ship_to_") }
      "Shipping address updated."
    else
      "Profile saved."
    end
  end
end
