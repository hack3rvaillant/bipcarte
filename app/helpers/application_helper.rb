module ApplicationHelper
  STATION_LABELS = {
    "cuisine" => "Cuisine",
    "bar" => "Bar"
  }.freeze

  # Libellé français du poste d'un plat (« Cuisine », « Bar ») pour l'admin et les tickets.
  def station_label(station)
    STATION_LABELS.fetch(station.to_s, station.to_s.capitalize)
  end
end
