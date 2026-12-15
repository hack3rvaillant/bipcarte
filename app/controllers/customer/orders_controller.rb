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
        items: request.request_parameters["items"],
        idempotency_key: request.headers["Idempotency-Key"]
      ).call

      if result.success?
        render json: order_payload(result.order), status: :created
      elsif result.rate_limited?
        RateLimit::Responder.json_429(self, error: result.error, retry_after: result.retry_after)
      else
        render json: { error: result.error }, status: :unprocessable_entity
      end
    end

    # GET /r/:slug/o/:order_id/confirmation — écran plein écran après envoi (F06).
    def confirmation
      @restaurant = Restaurant.find_by!(slug: params[:slug])
      @order = @restaurant.orders.find(params[:order_id])
    end

    # GET /r/:slug/o/:order_id — suivi de commande (F18 : numéro persistant, statut
    # Reçue / En préparation / Prête, rafraîchissement ≤ 5 s, tours F07).
    # Scopé par restaurant.slug + id : pas d'accès inter-restaurants (IDOR).
    def show
      @restaurant = Restaurant.find_by!(slug: params[:slug])
      @order = @restaurant.orders
        .includes(:table, order_rounds: { order_items: :menu_item })
        .find(params[:order_id])
    end

    private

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
        format.json { render json: { error: t("bipcarte.customer.orders.not_found") }, status: :not_found }
        format.html { render "customer/orders/not_found", status: :not_found }
        format.any { head :not_found }
      end
    end
  end
end
