class UsersController < ApplicationController
  allow_unauthenticated_access only: :show

  def show
    @user = User.find(params[:id])
    @listings = @user.listings.active.newest
    @follow = Current.user&.active_follows&.find_by(followed: @user)
  end
end
