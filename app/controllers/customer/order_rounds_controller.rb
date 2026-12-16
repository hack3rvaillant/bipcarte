module Customer
  # F07 — ajout d'un tour (Tour 2, Tour 3…) à une commande existante de la table.
  # Même service que T-08 (PlaceOrder) : recalcul serveur, validation, idempotence
  # (Idempotency-Key stockée sur le tour) et rate-limit 1 commande / 5 s / table.
  # Scopé par restaurant.slug + token de table + order_id : écrire sur une commande
  # exige la preuve de possession de la table (token du QR, comme la création F06).
  # Token inconnu, table d'une autre commande ou commande d'un autre restaurant ⇒ 404.
  class OrderRoundsController < ApplicationController
    allow_unauthenticated_access

    rescue_from ActiveRecord::RecordNotFound, with: :not_found

    def create
      @restaurant = Restaurant.find_by!(slug: params[:slug])
      if @restaurant.trial_expired?
        return render json: { error: t("bipcarte.trial_expired.api_error") }, status: :gone
      end

      table = @restaurant.tables.active.find_by!(token: params[:token])
      order = @restaurant.orders.find_by!(id: params[:order_id], table_id: table.id)

      result = PlaceOrder.new(
        table: order.table,
        order: order,
        items: request.request_parameters["items"],
        idempotency_key: request.headers["Idempotency-Key"]
      ).call

      if result.success?
        render json: round_payload(result.order, result.round), status: :created
      elsif result.rate_limited?
        RateLimit::Responder.json_429(self, error: result.error, retry_after: result.retry_after)
      else
        render json: { error: result.error }, status: :unprocessable_entity
      end
    end

    private

    def round_payload(order, round)
      {
        order_id: order.id,
        ticket_number: order.ticket_number,
        ticket_label: order.ticket_label,
        status: order.status,
        round_id: round.id,
        round_number: round.round_number,
        round_label: "Tour #{round.round_number}",
        redirect_url: customer_order_path(@restaurant.slug, order.id),
        tracking_url: customer_order_path(@restaurant.slug, order.id)
      }
    end

    def not_found
      respond_to do |format|
        format.json { render json: { error: "Commande introuvable." }, status: :not_found }
        format.html { render "customer/orders/not_found", status: :not_found }
        format.any { head :not_found }
      end
    end
  end
end
