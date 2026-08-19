class FollowersController < ApplicationController
  def index
    @user = User.from_param!(params[:username])

    unless Current.user.id == @user.id
      redirect_to user_path(@user), alert: "Only you can see who follows you."
      return
    end

    @follows = @user.passive_follows.includes(:follower).order(created_at: :desc)
  end
end
