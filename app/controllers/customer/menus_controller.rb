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
      # F07 : mode « ajout au tour suivant » depuis le suivi. La commande cible doit
      # appartenir à CETTE table et être encore active (jamais servie) ; sinon la
      # carte reste en mode commande normale.
      @add_order = @table.orders.active.find_by(id: params[:order_id]) if params[:order_id].present?
    end

    # F28 — disponibilité des plats pour le retrait à chaud (polling ≤ 5 s).
    # Jamais mis en cache : une bascule « épuisé » admin doit être visible immédiatement.
    def menu_availability
      @restaurant = Restaurant.find_by!(slug: params[:slug])
      @table = @restaurant.tables.active.find_by!(token: params[:token])

      response.headers["Cache-Control"] = "no-store"
      render json: { menu_item_ids: @restaurant.menu_items.available.order(:id).pluck(:id) }
    end

    private
      def table_not_found
        respond_to do |format|
          format.json { head :not_found }
          format.any { render "customer/menus/not_found", status: :not_found }
        end
      end
  end
end
