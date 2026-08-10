module Admin
  class DashboardController < BaseController
    def show
      @orders = Order.newest.limit(25)
      @listings = Listing.order(created_at: :desc).limit(25)
      @users = User.order(created_at: :desc).limit(15)
    end
  end
end
