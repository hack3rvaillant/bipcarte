module Admin
  # Socle commun du back-office : session gérant obligatoire (héritée de
  # ApplicationController / COM-9), layout admin, et périmètre unique
  # `Current.restaurant` — toute ressource est cherchée parmi celles du
  # restaurant du compte connecté, sinon 404.
  class BaseController < ApplicationController
    include AuthenticatedRateLimit

    layout "admin"

    before_action :set_current_restaurant
    before_action :require_active_trial

    helper_method :current_restaurant

    rescue_from ActiveRecord::RecordNotFound, with: :render_not_found

    private
      def current_restaurant
        Current.restaurant
      end

      # Essai expiré (COM-130) : le back-office est remplacé par la page
      # « Essai terminé » (403), sans écriture ni accès aux données.
      def require_active_trial
        render_trial_expired(context: :admin, status: :forbidden) if current_restaurant.trial_expired?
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

      # URL absolue encodée dans le QR d'une table : #{request.base_url}/r/#{slug}/t/#{token}.
      # Partagée par la planche imprimable (/admin/tables/print) et la page Tester.
      def qr_url_for(table)
        "#{request.base_url}#{table.scan_path}"
      end
      helper_method :qr_url_for
  end
end
