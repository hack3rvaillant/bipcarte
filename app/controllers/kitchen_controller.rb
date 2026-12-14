class KitchenController < Kitchen::BaseController
  def index
    @orders = current_restaurant.orders.for_day.active.newest_first
      .includes(:table, order_rounds: { order_items: :menu_item })
  end
end
