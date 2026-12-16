module Admin
  # Socle commun du back-office : session gérant obligatoire (héritée de
  # ApplicationController / COM-9), layout admin, et périmètre unique
  # `Current.restaurant` — toute ressource est cherchée parmi celles du
  # restaurant du compte connecté, sinon 404.
  class BaseController < ApplicationController
    include AuthenticatedRateLimit

    layout "admin"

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
        render "admin/errors/not_found", status: :not_found
      end

      # Place un nouvel élément en fin de liste de ses voisins.
      def next_position(scope)
        (scope.maximum(:position) || -1) + 1
      end
  end
end
