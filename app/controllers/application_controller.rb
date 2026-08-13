class ApplicationController < ActionController::Base
  include Authentication
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern, if: -> { !request.path.start_with?("/webhooks/") }

  before_action :redirect_to_canonical_host

  private

  # Keep users on APP_HOST (magicshire.com) so the session cookie set there is
  # sent on the way back from PayPal. The Render hostname is a second origin.
  def redirect_to_canonical_host
    canonical = AppConfig.canonical_host
    return if canonical.blank? || request.host == canonical
    return unless request.host.end_with?(".onrender.com")
    return if canonical.end_with?(".onrender.com")
    return unless request.get? || request.head?
    return if request.path == "/up" || request.path.start_with?("/webhooks/")

    redirect_to "#{AppConfig.app_host.chomp('/')}#{request.fullpath}",
                status: :moved_permanently,
                allow_other_host: true
  end
end
