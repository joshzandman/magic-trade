class SitemapsController < ApplicationController
  allow_unauthenticated_access

  def show
    @listings = Listing.active.includes(:user)
    @users = User.not_deleted.not_banned
    expires_in 1.hour, public: true
  end
end
