class DisplayController < ApplicationController
  # Écran d'appel public pour l'instant ; sa protection sera tranchée en M2.
  allow_unauthenticated_access

  def index
    # MVP mono-établissement : abonné aux commandes prêtes du premier restaurant.
    # L'écran complet (plein écran, texte très grand) est livré par T-11 (F19).
    @restaurant = Restaurant.order(:id).first
  end
end
