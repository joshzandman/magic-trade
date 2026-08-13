module Admin
  class LiveController < BaseController
    def show
      @events = LiveEvent.includes(:actor).recent.limit(50)
      @viewers = Presence.online.members.includes(:user)
      @member_count = Presence.online.members.count
      @guest_count = Presence.online.guests.count
      @visit_months = Visit.month_rows
      @today_visits = Visit.today_total
    end
  end
end
