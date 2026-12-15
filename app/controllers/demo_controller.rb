# COM-108 : point d'entrée unique de la démo publique (kit Léon).
# Résout dynamiquement la table 1 active du restaurant démo `bipcarte` et
# redirige vers sa carte ; aucun token n'est hardcodé.
class DemoController < ApplicationController
  allow_unauthenticated_access

  rescue_from ActiveRecord::RecordNotFound, with: :not_found

  def show
    return head :not_found unless ApplicationController.demo_public_enabled?

    restaurant = Restaurant.find_by!(slug: ApplicationController::DEMO_RESTAURANT_SLUG)
    # Première table active par ordre stable (id), sans dépendre du libellé.
    table = restaurant.tables.active.order(:id).first!

    redirect_to customer_menu_path(restaurant.slug, table.token), status: :found
  end

  private
    def not_found
      head :not_found
    end
end
