module Admin
  class DashboardController < BaseController
    def index
      @categories_count = current_restaurant.categories.count
      @menu_items_count = current_restaurant.menu_items.count
      @tables_count = current_restaurant.tables.count
    end
  end
end
