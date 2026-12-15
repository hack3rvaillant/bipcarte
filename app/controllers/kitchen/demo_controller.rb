module Kitchen
  # COM-108 : vue cuisine LECTURE SEULE de la démo publique, scopée au restaurant
  # `bipcarte`, sans session gérant quand la démo publique est ouverte. Aucune
  # action de transition ni ticket imprimable n'est accessible par cette route.
  # Hors démo publique : comportement normal de l'espace cuisine (session requise).
  class DemoController < ApplicationController
    allow_unauthenticated_access if: -> { ApplicationController.demo_public_enabled? }

    before_action :require_demo_public!

    def show
      restaurant = Restaurant.find_by!(slug: ApplicationController::DEMO_RESTAURANT_SLUG)

      @restaurant = restaurant
      @orders = restaurant.orders.for_day.active.newest_first
        .includes(:table, order_rounds: { order_items: :menu_item })
    rescue ActiveRecord::RecordNotFound
      head :not_found
    end

    private
      def require_demo_public!
        head :not_found unless ApplicationController.demo_public_enabled?
      end
  end
end
