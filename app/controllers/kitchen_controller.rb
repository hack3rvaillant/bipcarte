class KitchenController < Kitchen::BaseController
  def index
    @orders = kitchen_orders
  end
end
