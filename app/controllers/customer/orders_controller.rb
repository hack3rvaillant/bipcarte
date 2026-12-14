module Customer
  class OrdersController < ApplicationController
    allow_unauthenticated_access

    def show
      @slug = params[:slug]
      @order_id = params[:order_id]
    end
  end
end
