module Admin
  class LiveController < BaseController
    def show
      @events = LiveEvent.includes(:actor).recent.limit(50)
      @viewers = Presence.online.includes(:user)
      @online_count = @viewers.size
    end
  end
end
