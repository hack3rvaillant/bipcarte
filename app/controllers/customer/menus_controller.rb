module Customer
  class MenusController < ApplicationController
    allow_unauthenticated_access

    rescue_from ActiveRecord::RecordNotFound, with: :table_not_found

    def show
      @restaurant = Restaurant.find_by!(slug: params[:slug])
      @table = @restaurant.tables.active.find_by!(token: params[:token])

      @categories = @restaurant.categories.ordered.to_a
      @menu_items_by_category = @restaurant.menu_items.available.ordered
        .includes(option_groups: :options)
        .where(category_id: @categories.map(&:id))
        .group_by(&:category_id)
      @active_orders = @table.orders.active.order(:ticket_number)
    end

    private
      def table_not_found
        render "customer/menus/not_found", status: :not_found
      end
  end
end
