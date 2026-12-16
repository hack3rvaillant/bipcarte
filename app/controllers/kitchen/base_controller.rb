module Kitchen
  # Socle de l'espace cuisine : session gérant obligatoire (héritée de
  # ApplicationController / COM-9), périmètre unique `Current.restaurant` —
  # toute commande ou tour d'un autre restaurant répond 404.
  class BaseController < ApplicationController
    include AuthenticatedRateLimit

    before_action :set_current_restaurant
    before_action :require_active_trial

    helper_method :current_restaurant

    rescue_from ActiveRecord::RecordNotFound, with: :render_not_found

    private
      def current_restaurant
        Current.restaurant
      end

      # Essai expiré (COM-130) : le KDS et les tickets sont remplacés par la
      # page « Essai terminé » (403), sans écriture.
      def require_active_trial
        render_trial_expired(context: :kitchen, status: :forbidden) if current_restaurant.trial_expired?
      end

      # File active du jour pour le KDS, la plus récente en tête.
      def kitchen_orders
        current_restaurant.orders.for_day.active.newest_first
          .includes(:table, order_rounds: { order_items: :menu_item })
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
