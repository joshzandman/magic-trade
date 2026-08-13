class PresencesController < ApplicationController
  def create
    Presence.heartbeat!(Current.user, path: params[:path])
    head :no_content
  end
end
