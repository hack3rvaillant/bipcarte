module Admin
  class DashboardController < BaseController
    def index
      @dashboard = AdminDashboardSummary.new(current_restaurant)
    end
  end
end
