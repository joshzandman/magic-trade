module Admin
  class BaseController < ApplicationController
    before_action :require_admin!

    layout "application"

    private

    def require_admin!
      return if Current.user&.admin?

      redirect_to root_path, alert: "Admin only."
    end
  end
end
