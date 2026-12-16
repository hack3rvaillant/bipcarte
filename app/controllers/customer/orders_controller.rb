module Customer
  class OrdersController < ApplicationController
    allow_unauthenticated_access

    rescue_from ActiveRecord::RecordNotFound, with: :not_found

    # POST /r/:slug/t/:token/orders (F06) — création transactionnelle de la commande
    # à partir du panier local, avec recalcul serveur, idempotence et rate-limit.
    def create
      @restaurant = Restaurant.find_by!(slug: params[:slug])
      if @restaurant.trial_expired?
        return render json: { error: t("bipcarte.trial_expired.api_error") }, status: :gone
      end

      @table = @restaurant.tables.active.find_by!(token: params[:token])
      return if reject_anti_flood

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
      return render_trial_expired(context: :customer, status: :gone) if @restaurant.trial_expired?

      @order = @restaurant.orders.find(params[:order_id])
    end

    # GET /r/:slug/o/:order_id — suivi de commande (F18 : numéro persistant, statut
    # Reçue / En préparation / Prête, rafraîchissement ≤ 5 s, tours F07).
    # Scopé par restaurant.slug + id : pas d'accès inter-restaurants (IDOR).
    def show
      @restaurant = Restaurant.find_by!(slug: params[:slug])
      return render_trial_expired(context: :customer, status: :gone) if @restaurant.trial_expired?

      @order = @restaurant.orders
        .includes(:table, order_rounds: { order_items: :menu_item })
        .find(params[:order_id])
    end

    private

    # Anti-flood panier invalide (F4, T5) : 20 POST / 60 s / table, toutes
    # réponses confondues (y compris 422 et clé d'idempotence trop longue),
    # compté AVANT la validation du panier et l'idempotence. Politique
    # :customer_order_anti_flood (cache, :fail_open journalisé). Le quota
    # 1 commande / 5 s / table en base + verrou reste prioritaire et inchangé.
    def reject_anti_flood
      policy = RateLimit::Policies.fetch(:customer_order_anti_flood)
      result = RateLimit::CacheLimiter.new(policy, key: @table.id).check
      return false unless result.rate_limited?

      RateLimit::Responder.json_429(self, error: t("bipcarte.rate_limit.customer_order_anti_flood"),
        retry_after: result.retry_after)
      true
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
        format.json { render json: { error: t("bipcarte.customer.orders.not_found") }, status: :not_found }
        format.html { render "customer/orders/not_found", status: :not_found }
        format.any { head :not_found }
      end
    end
  end
end
