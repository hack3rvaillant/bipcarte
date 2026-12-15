module Staff
  # Prise de commande par le personnel (F26) : écran de saisie mobile-first `/staff`,
  # envoi `POST /staff/orders` via le pipeline partagé PlaceOrder (actor "staff"),
  # puis confirmation plein écran avec le numéro de commande à annoncer au client.
  class OrdersController < BaseController
    def new
      load_menu
      @cart = current_cart
      @idempotency_key = session_idempotency_key
    end

    def create
      table = current_restaurant.tables.active.find(params[:table_id])
      cart = current_cart

      # La clé du formulaire prime (rejeu d'un ancien onglet après rotation de la
      # clé de session) ; si le champ est absent (formulaire altéré, script), on
      # retombe sur la clé de session pour ne jamais créer de commande sans clé.
      key = params[:idempotency_key].presence || session_idempotency_key
      result = PlaceOrder.new(
        table: table,
        items: cart.items_payload,
        idempotency_key: key,
        actor: "staff"
      ).call

      if result.success?
        cart.clear!
        session[:staff_idempotency_key] = SecureRandom.uuid
        redirect_to staff_order_confirmation_path(result.order)
      else
        @error = result.error
        @cart = cart
        @idempotency_key = session_idempotency_key
        load_menu
        if result.rate_limited?
          RateLimit::Responder.html_429(self, retry_after: result.retry_after, template: :new)
        else
          render :new, status: :unprocessable_entity
        end
      end
    end

    def confirmation
      @order = current_restaurant.orders.find(params[:id])
      @rounds = @order.order_rounds.order(:round_number).includes(:order_items)
    end

    private
      def current_cart
        StaffCart.new(current_restaurant, session)
      end

      # Jeton d'idempotence généré par formulaire (caché) : deux envois du même
      # formulaire (double-tap, retour navigateur) portent la même clé ⇒ une seule commande.
      def session_idempotency_key
        session[:staff_idempotency_key] ||= SecureRandom.uuid
      end

      def load_menu
        @restaurant = current_restaurant
        @tables = current_restaurant.tables.active.order(:label)
        @categories = current_restaurant.categories.ordered.to_a
        @menu_items_by_category = current_restaurant.menu_items.available.ordered
          .includes(option_groups: :options)
          .where(category_id: @categories.map(&:id))
          .group_by(&:category_id)
      end
  end
end
