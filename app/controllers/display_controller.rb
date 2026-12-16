class DisplayController < ApplicationController
  # Écran d'appel public (F19) : TV ou tablette du restaurant, lecture seule,
  # aucune session ni contrôle staff, aucune donnée personnelle.
  allow_unauthenticated_access

  def index
    # MVP mono-établissement : abonné aux commandes prêtes du premier restaurant.
    # Le filtrage par restaurant empêche toute fuite inter-établissements (pas d'IDOR).
    @restaurant = Restaurant.order(:id).first
    @service_mode = @restaurant&.service_mode || "comptoir"
    @ready_orders = @restaurant ? @restaurant.orders.ready_for_display : []
  end
end
