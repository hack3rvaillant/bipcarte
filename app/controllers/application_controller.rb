class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  # Chemins publics sans HTTP Basic sur staging (tunnel self-service COM-128) :
  # landing, inscription, back-office admin (dont login/onboarding), cuisine,
  # carte client /r/* ; /display et /staff restent protégés par Basic.
  STAGING_PUBLIC_PATHS = %w[/ /mentions-legales /cgu /demo_requests /inscription].freeze
  STAGING_PUBLIC_PREFIXES = %w[/admin /kitchen /r/].freeze

  # Staging uniquement (STAGING_PROTECTED=true dans la destination Kamal staging) :
  # HTTP Basic sur toute l'application sauf /up (sonde kamal-proxy) + les pages
  # publiques de la landing ; noindex sur toutes les réponses.
  before_action :protect_staging

  # Auth gérant : toutes les routes sont protégées par défaut (302 /admin/login),
  # les espaces publics déclarent `allow_unauthenticated_access` explicitement.
  # Déclaré après protect_staging pour que le Basic Auth staging passe en premier.
  include Authentication

  # i18n (COM-84) : chaque requête tourne dans une locale déclarée (fr-FR pour
  # l'instant), et la réponse l'annonce via Content-Language.
  around_action :switch_locale

  private
    # Seule une locale explicitement déclarée dans I18n.available_locales peut
    # être choisie : ?locale=en est ignoré sans erreur et retombe sur fr-FR.
    # Aucune locale n'est mémorisée en session : la requête est autonome.
    def switch_locale(&action)
      locale = requested_locale || I18n.default_locale

      I18n.with_locale(locale) do
        response.headers["Content-Language"] = locale.to_s
        action.call
      end
    end

    def requested_locale
      requested = params[:locale].to_s.presence
      return if requested.nil?

      I18n.available_locales.find { |locale| locale.to_s == requested }
    end

    # Page dédiée « Essai terminé » (COM-130) : rendue à la place de l'espace
    # demandé, sans écriture ni création de session. Layout public minimal
    # (pas de navigation admin) pour ne rien exposer du restaurant.
    def render_trial_expired(context:, status:)
      @trial_context = context
      render "trial_expired/show", layout: "application", status: status
    end

    def protect_staging
      return unless ENV["STAGING_PROTECTED"] == "true"

      response.headers["X-Robots-Tag"] = "noindex, nofollow"
      return if request.path == "/up" || staging_public_path?(request.path)

      authenticate_or_request_with_http_basic("Bipcarte staging") do |username, password|
        expected_user = ENV.fetch("STAGING_BASIC_AUTH_USER", "")
        expected_password = ENV.fetch("STAGING_BASIC_AUTH_PASSWORD", "")

        ActiveSupport::SecurityUtils.secure_compare(username.to_s, expected_user) &
          ActiveSupport::SecurityUtils.secure_compare(password.to_s, expected_password)
      end
    end

    def staging_public_path?(path)
      path = path.chomp("/") unless path == "/"
      return true if STAGING_PUBLIC_PATHS.include?(path)

      STAGING_PUBLIC_PREFIXES.any? do |prefix|
        if prefix.end_with?("/")
          path.start_with?(prefix)
        else
          path == prefix || path.start_with?("#{prefix}/")
        end
      end
    end
end
