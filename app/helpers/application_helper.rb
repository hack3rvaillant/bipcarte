module ApplicationHelper
  # Libellés de poste et de colonnes KDS : traduits depuis config/locales/fr-FR.yml.
  # Une valeur inconnue retombe sur une forme lisible (jamais de clé manquante affichée).
  def station_label(station)
    key = station.to_s
    I18n.t("bipcarte.helpers.station.#{key}", default: key.capitalize)
  end

  def kitchen_section_title(status)
    key = status.to_s
    I18n.t("bipcarte.helpers.kitchen_section.#{key}", default: key)
  end

  # Supplément d'option affiché en ticket/cuisine : « +2,50 € » ou nil si inclus.
  def option_delta_label(cents)
    cents = cents.to_i
    return if cents.zero?

    "+#{MoneyFormatting.cents_to_euros(cents)}"
  end

  # Pages servies sur staging protégé : jamais indexées (en-tête X-Robots-Tag
  # posé par ApplicationController#protect_staging, meta miroir dans le layout).
  def staging_noindex?
    ENV["STAGING_PROTECTED"] == "true"
  end
end
