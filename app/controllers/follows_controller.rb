class FollowsController < ApplicationController
  def create
    followed = User.from_param!(params[:user_id])

    unless followed.followable?
      redirect_back fallback_location: user_path(followed), alert: "You can only follow sellers."
      return
    end

    follow = Current.user.active_follows.find_or_initialize_by(followed: followed)

    if follow.persisted? || follow.save
      redirect_back fallback_location: user_path(followed), notice: "Following #{followed.display_name}."
    else
      redirect_back fallback_location: user_path(followed), alert: follow.errors.full_messages.to_sentence
    end
  end

  def destroy
    follow = Current.user.active_follows.find(params[:id])
    followed = follow.followed
    follow.destroy!
    redirect_back fallback_location: user_path(followed), notice: "Unfollowed #{followed.display_name}."
  end
end
