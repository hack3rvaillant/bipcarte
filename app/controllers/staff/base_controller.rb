module Staff
  # Socle de l'espace personnel (/staff, F26) : même session que /kitchen (héritée
  # de ApplicationController / COM-9) et périmètre unique `Current.restaurant` —
  # aucune table ni aucun plat d'un autre restaurant n'est accessible (404).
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

      # Essai expiré (COM-130) : la prise de commande staff est également
      # désactivée (même pipeline de commande que la carte client).
      def require_active_trial
        render_trial_expired(context: :staff, status: :forbidden) if current_restaurant.trial_expired?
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
