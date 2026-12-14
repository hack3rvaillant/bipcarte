module Customer
  class OrdersController < ApplicationController
    def show
      @slug = params[:slug]
      @order_id = params[:order_id]
    end
  end
end
