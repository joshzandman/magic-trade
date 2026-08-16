module Admin
  class LiveController < BaseController
    def show
      @events = LiveEvent.includes(:actor).recent.limit(LiveEvent::KEEP)
      locals = Presence.presence_locals
      @viewers = locals[:viewers]
      @member_count = locals[:member_count]
      @guest_count = locals[:guest_count]
    end
  end
end
