module Admin
  class LiveController < BaseController
    def show
      @events = LiveEvent.includes(:actor).recent.limit(LiveEvent::KEEP)
      locals = Presence.presence_locals
      @viewers = locals[:viewers]
      @member_count = locals[:member_count]
      @guest_count = locals[:guest_count]
      @today_visits = locals[:today_visits]
    end
  end
end
