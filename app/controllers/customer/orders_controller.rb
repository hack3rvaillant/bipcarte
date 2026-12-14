module Customer
  class OrdersController < ApplicationController
    allow_unauthenticated_access

    rescue_from ActiveRecord::RecordNotFound, with: :not_found

    # POST /r/:slug/t/:token/orders (F06) — création transactionnelle de la commande
    # à partir du panier local, avec recalcul serveur, idempotence et rate-limit.
    def create
      @restaurant = Restaurant.find_by!(slug: params[:slug])
      @table = @restaurant.tables.active.find_by!(token: params[:token])

      result = PlaceOrder.new(
        table: @table,
        items: cart_items,
        idempotency_key: request.headers["Idempotency-Key"]
      ).call

      if result.success?
        render json: order_payload(result.order), status: :created
      else
        render json: { error: result.error },
               status: result.rate_limited? ? :too_many_requests : :unprocessable_entity
      end
    end

    # GET /r/:slug/o/:order_id/confirmation — écran plein écran après envoi (F06).
    def confirmation
      @restaurant = Restaurant.find_by!(slug: params[:slug])
      @order = @restaurant.orders.find(params[:order_id])
    end

    # GET /r/:slug/o/:order_id — suivi de commande (F18 partiel : statut Reçue + F10).
    # Scopé par restaurant.slug + id : pas d'accès inter-restaurants (IDOR).
    def show
      @restaurant = Restaurant.find_by!(slug: params[:slug])
      @order = @restaurant.orders.find(params[:order_id])
    end

    private

    def cart_items
      raw = request.request_parameters["items"]
      return [] unless raw.is_a?(Array)

      raw.filter_map do |item|
        next unless item.is_a?(Hash)

        item.slice("menu_item_id", "qty", "note", "option_ids").tap do |attributes|
          attributes["option_ids"] = Array(attributes["option_ids"])
        end
      end
    end

    def order_payload(order)
      {
        order_id: order.id,
        ticket_number: order.ticket_number,
        ticket_label: order.ticket_label,
        status: order.status,
        redirect_url: customer_order_confirmation_path(@restaurant.slug, order.id),
        tracking_url: customer_order_path(@restaurant.slug, order.id)
      }
    end

    def not_found
      respond_to do |format|
        format.json { render json: { error: "Table ou commande introuvable." }, status: :not_found }
        format.html { render "customer/orders/not_found", status: :not_found }
        format.any { head :not_found }
      end
    end
  end
end
