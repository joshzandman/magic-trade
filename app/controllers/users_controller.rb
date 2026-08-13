class UsersController < ApplicationController
  allow_unauthenticated_access only: :show

  def show
    @user = User.find(params[:id])
    @filter = params[:filter].to_s
    @filter = "all" unless %w[all active].include?(@filter)

    if @user.inactive?
      @listings = Listing.none
      @active_count = 0
      @follow = nil
    else
      scope = @user.listings.profile_visible.newest
      scope = scope.active if @filter == "active"
      @listings = scope

      @active_count = @user.listings.active.count
      # authenticated? resumes the session (show allows guests, so this is required).
      @follow = authenticated? ? Current.user.active_follows.find_by(followed: @user) : nil
    end
  end
end
