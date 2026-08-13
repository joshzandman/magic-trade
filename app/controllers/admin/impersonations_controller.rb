module Admin
  class ImpersonationsController < ApplicationController
    def destroy
      unless impersonating?
        redirect_to root_path, alert: "You’re not viewing as another user."
        return
      end

      name = Current.user.display_name
      stop_impersonating
      redirect_to admin_root_path, notice: "Stopped viewing as #{name}."
    end
  end
end
