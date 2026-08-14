class SavedSearchesController < ApplicationController
  def index
    @saved_searches = Current.user.saved_searches.recent_first
  end

  def create
    search = Current.user.saved_searches.build(query: params[:query].presence || params[:q])
    if search.save
      redirect_back fallback_location: search_path(q: search.query), notice: "Watching “#{search.query}”. We’ll notify you when something matches."
    else
      redirect_back fallback_location: search_path, alert: search.errors.full_messages.to_sentence.presence || "Couldn’t save that search."
    end
  end

  def destroy
    search = Current.user.saved_searches.find(params[:id])
    search.destroy!
    redirect_back_to saved_searches_path, notice: "Stopped watching “#{search.query}”."
  end
end
