module Kitchen
  # Socle de l'espace cuisine : session gérant obligatoire (héritée de
  # ApplicationController / COM-9), périmètre unique `Current.restaurant` —
  # toute commande ou tour d'un autre restaurant répond 404.
  class BaseController < ApplicationController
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
