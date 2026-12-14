module Kitchen
  # F23 — ticket imprimable 80 mm d'un tour pour un seul poste (cuisine, bar…).
  # Ne contient que les lignes du poste demandé.
  class TicketsController < BaseController
    def show
      @round = OrderRound.joins(:order)
        .where(orders: { restaurant_id: current_restaurant.id })
        .find(params[:order_round_id])
      @order = @round.order
      @station = params[:station].presence || "cuisine"
      raise ActiveRecord::RecordNotFound unless MenuItem::STATIONS.include?(@station)

      @items = @round.items_for_station(@station)
      render layout: "ticket"
    end
  end
end
