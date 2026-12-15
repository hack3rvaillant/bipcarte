class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  # Chemins publics de la landing : démo/validation board sur staging sans Basic.
  # Tout le reste (/admin, /kitchen, /display, /r/*, /manifest…) reste protégé.
  STAGING_PUBLIC_PATHS = %w[/ /mentions-legales /cgu /demo_requests].freeze

  # Démo autonome publique (COM-108) : ouverte UNIQUEMENT si STAGING_PROTECTED
  # ET STAGING_DEMO_PUBLIC valent "true", et uniquement pour le restaurant démo
  # `bipcarte` (Kebab du Coin). Allowlist exhaustive, méthode + chemin exacts.
  DEMO_RESTAURANT_SLUG = "bipcarte"
  STAGING_DEMO_PUBLIC_PATHS = %w[/demo /kitchen/demo].freeze
  STAGING_DEMO_ROUTES = [
    [ "GET",  %r{\A/r/bipcarte/t/(?<token>[^/]+)\z} ],
    [ "GET",  %r{\A/r/bipcarte/t/(?<token>[^/]+)/menu_availability\z} ],
    [ "POST", %r{\A/r/bipcarte/t/(?<token>[^/]+)/orders\z} ],
    [ "GET",  %r{\A/r/bipcarte/o/(?<order_id>\d+)\z} ],
    [ "GET",  %r{\A/r/bipcarte/o/(?<order_id>\d+)/confirmation\z} ]
  ].freeze

  def self.demo_public_enabled?
    ENV["STAGING_PROTECTED"] == "true" && ENV["STAGING_DEMO_PUBLIC"] == "true"
  end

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

    def protect_staging
      return unless ENV["STAGING_PROTECTED"] == "true"

      response.headers["X-Robots-Tag"] = "noindex, nofollow"
      return if request.path == "/up" || STAGING_PUBLIC_PATHS.include?(request.path) ||
                staging_demo_public_request?

      authenticate_or_request_with_http_basic("Bipcarte staging") do |username, password|
        expected_user = ENV.fetch("STAGING_BASIC_AUTH_USER", "")
        expected_password = ENV.fetch("STAGING_BASIC_AUTH_PASSWORD", "")

        ActiveSupport::SecurityUtils.secure_compare(username.to_s, expected_user) &
          ActiveSupport::SecurityUtils.secure_compare(password.to_s, expected_password)
      end
    end

    # Allowlist stricte de la démo publique : /demo, /kitchen/demo, et les routes
    # client /r/bipcarte/* uniquement pour une table active (token) ou une commande
    # du restaurant démo dont la table est active. Jamais d'autre slug ni d'autre route.
    def staging_demo_public_request?
      return false unless self.class.demo_public_enabled?
      return true if STAGING_DEMO_PUBLIC_PATHS.include?(request.path)

      STAGING_DEMO_ROUTES.each do |http_method, pattern|
        next unless request.request_method == http_method

        match = pattern.match(request.path)
        next unless match

        return demo_active_table_token?(match[:token]) if match.names.include?("token")

        return demo_order_on_active_table?(match[:order_id])
      end
      false
    end

    def demo_active_table_token?(token)
      restaurant = Restaurant.find_by(slug: DEMO_RESTAURANT_SLUG)
      return false if restaurant.nil?

      restaurant.tables.active.exists?(token: token)
    end

    def demo_order_on_active_table?(order_id)
      Order.joins(:restaurant, :table)
        .where(restaurants: { slug: DEMO_RESTAURANT_SLUG }, tables: { active: true })
        .exists?(id: order_id)
    end
end
