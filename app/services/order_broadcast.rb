# Diffusion des mises à jour de commande vers les trois écrans abonnés (F22/F23/F27) :
# - /kitchen : carte du board (nouvelles commandes et changements de statut) ;
# - suivi client : statut de la commande (consommé par T-10, état relu au polling sinon) ;
# - /display : numéros prêts (écran finalisé par T-11).
# Appelé par OrderBroadcastJob (asynchrone, après commit) : un échec de diffusion
# ne remet jamais en cause la création ou la transition de statut.
class OrderBroadcast
  def initialize(order)
    @order = order
    @restaurant = order.restaurant
  end

  def call
    broadcast_kitchen
    broadcast_tracking
    broadcast_display
  end

  private

    def broadcast_kitchen
      Turbo::StreamsChannel.broadcast_update_to(
        "kitchen_orders_#{@restaurant.id}",
        target: "kitchen_board",
        renderable: Kitchen::BoardComponent.new(orders: kitchen_orders)
      )
    end

    def broadcast_tracking
      Turbo::StreamsChannel.broadcast_update_to(
        "order_#{@order.id}",
        target: "order_status_#{@order.id}",
        renderable: Customer::OrderStatusComponent.new(order: @order)
      )
    end

    def broadcast_display
      ready_orders = @restaurant.orders.ready_for_display

      Turbo::StreamsChannel.broadcast_update_to(
        "display_#{@restaurant.id}",
        target: "display_ready_orders",
        renderable: Display::ReadyOrdersComponent.new(orders: ready_orders, service_mode: @restaurant.service_mode)
      )
    end

    def kitchen_orders
      @restaurant.orders.for_day.active.newest_first
        .includes(:table, order_rounds: { order_items: :menu_item })
    end
end
