module Admin
  class UsersController < BaseController
    before_action :set_user, only: %i[show ban unban impersonate]

    def index
      @q = params[:q].to_s.strip
      @users = User.search(@q).order(created_at: :desc)
      @user_count = User.count
    end

    def show
      @listings = @user.listings.includes(photos_attachments: :blob).order(updated_at: :desc)
      @purchases = @user.orders_as_buyer.recorded.includes(:seller, listing: { photos_attachments: :blob }).newest.limit(20)
      @sales = @user.orders_as_seller.recorded.includes(:buyer, listing: { photos_attachments: :blob }).newest.limit(20)
      @listing_counts = @user.listings.group(:status).count
      @purchase_count = @user.orders_as_buyer.recorded.count
      @sale_count = @user.orders_as_seller.recorded.count
    end

    def ban
      Users::Ban.call(user: @user, by: Current.user)
      redirect_to admin_user_path(@user), notice: "#{@user.legal_name} is no longer active. Their listings and open offers were removed."
    rescue Users::Ban::Error => e
      redirect_to admin_user_path(@user), alert: e.message
    end

    def unban
      Users::Unban.call(user: @user, by: Current.user)
      redirect_to admin_user_path(@user), notice: "#{@user.legal_name} can sign in again. Removed listings stay removed."
    rescue Users::Unban::Error => e
      redirect_to admin_user_path(@user), alert: e.message
    end

    def impersonate
      if impersonating?
        redirect_to admin_user_path(@user), alert: "Stop viewing as the current user first."
        return
      end
      if @user.admin?
        redirect_to admin_user_path(@user), alert: "You can’t view the app as another admin."
        return
      end
      if @user == Current.user
        redirect_to admin_user_path(@user), alert: "You’re already signed in as this user."
        return
      end
      if @user.deleted?
        redirect_to admin_user_path(@user), alert: "This account was deleted."
        return
      end

      start_impersonating(@user)
      redirect_to my_listings_path, notice: "Viewing MagicShire as #{@user.legal_name}."
    end

    private

    def set_user
      @user = User.from_param!(params[:id])
    end
  end
end
