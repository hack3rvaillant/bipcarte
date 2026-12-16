module Staff
  # Socle de l'espace personnel (/staff, F26) : même session que /kitchen (héritée
  # de ApplicationController / COM-9) et périmètre unique `Current.restaurant` —
  # aucune table ni aucun plat d'un autre restaurant n'est accessible (404).
  class BaseController < ApplicationController
    include AuthenticatedRateLimit

    before_action :set_current_restaurant

    helper_method :current_restaurant

    rescue_from ActiveRecord::RecordNotFound, with: :render_not_found

    private
      def current_restaurant
        Current.restaurant
      end

      def set_current_restaurant
        Current.restaurant = Current.user&.restaurant
        raise ActiveRecord::RecordNotFound if Current.restaurant.nil?
      end

      def render_not_found
        head :not_found
      end
  end
end
