class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  # Staging uniquement (STAGING_PROTECTED=true dans la destination Kamal staging) :
  # HTTP Basic sur toute l'application sauf /up (sonde kamal-proxy) + noindex.
  before_action :protect_staging

  # Auth gérant : toutes les routes sont protégées par défaut (302 /admin/login),
  # les espaces publics déclarent `allow_unauthenticated_access` explicitement.
  # Déclaré après protect_staging pour que le Basic Auth staging passe en premier.
  include Authentication

  private
    def protect_staging
      return unless ENV["STAGING_PROTECTED"] == "true"

      response.headers["X-Robots-Tag"] = "noindex, nofollow"
      return if request.path == "/up"

      authenticate_or_request_with_http_basic("Bipcarte staging") do |username, password|
        expected_user = ENV.fetch("STAGING_BASIC_AUTH_USER", "")
        expected_password = ENV.fetch("STAGING_BASIC_AUTH_PASSWORD", "")

        ActiveSupport::SecurityUtils.secure_compare(username.to_s, expected_user) &
          ActiveSupport::SecurityUtils.secure_compare(password.to_s, expected_password)
      end
    end
end
