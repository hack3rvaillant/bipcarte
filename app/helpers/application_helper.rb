module ApplicationHelper
  STATION_LABELS = {
    "cuisine" => "Cuisine",
    "bar" => "Bar"
  }.freeze

  KITCHEN_SECTION_TITLES = {
    "received" => "Nouvelles",
    "preparing" => "En préparation",
    "ready" => "Prêtes"
  }.freeze

  def station_label(station)
    STATION_LABELS.fetch(station.to_s, station.to_s.capitalize)
  end

  def kitchen_section_title(status)
    KITCHEN_SECTION_TITLES.fetch(status.to_s, status.to_s)
  end

  # Supplément d'option affiché en ticket/cuisine : « +2,50 € » ou nil si inclus.
  def option_delta_label(cents)
    cents = cents.to_i
    return if cents.zero?

    "+#{MoneyFormatting.cents_to_euros(cents)}"
  end
end
