require_relative "boot"

require "rails/all"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module Bipcarte
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # `rubocop` holds RuboCop custom cops loaded by RuboCop itself (not Zeitwerk).
    config.autoload_lib(ignore: %w[assets tasks rubocop])

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")

    # i18n (COM-84) : le français fr-FR est la langue de base ET la seule locale
    # disponible pour le moment. Les textes applicatifs vivent dans
    # config/locales/fr-FR.yml ; les messages Rails (erreurs de validation, dates,
    # nombres) viennent de la gem rails-i18n (chargée pour les locales déclarées ici).
    # Ajouter une langue = décision produit explicite, puis compléter
    # config.i18n.available_locales et le fichier de locale correspondant.
    config.i18n.default_locale = :"fr-FR"
    config.i18n.available_locales = [ :"fr-FR" ]
    # Toute locale non déclarée (I18n.locale = :en, paramètre ?locale=en) est refusée.
    config.i18n.enforce_available_locales = true
  end
end
