module Customer
  class MenusController < ApplicationController
    allow_unauthenticated_access

    rescue_from ActiveRecord::RecordNotFound, with: :table_not_found

    before_action :enforce_customer_menu_rate_limit, only: :show
    before_action :enforce_menu_availability_rate_limit, only: :menu_availability

    def show
      @restaurant = Restaurant.find_by!(slug: params[:slug])
      return render_trial_expired(context: :customer, status: :gone) if @restaurant.trial_expired?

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
      if @restaurant.trial_expired?
        return render json: { error: t("bipcarte.trial_expired.api_error") }, status: :gone
      end

      @table = @restaurant.tables.active.find_by!(token: params[:token])

      render json: { menu_item_ids: @restaurant.menu_items.available.order(:id).pluck(:id) }
    end

    private
      # Page carte client (spec §3) : 60 GET / 60 s / IP, cache, :fail_open.
      # Contrôlé AVANT les lookups restaurant/table : un refus n'effectue
      # aucune requête métier. Store indisponible ⇒ requête traitée + log
      # rate_limit.store_unavailable.
      def enforce_customer_menu_rate_limit
        policy = RateLimit::Policies.fetch(:customer_menu)
        result = RateLimit::CacheLimiter.new(policy, key: request.remote_ip).check
        return if result.allowed?

        RateLimit::Responder.component_429(
          self,
          retry_after: result.retry_after,
          component: Ui::RateLimitUnavailableComponent.new(
            title: t("bipcarte.rate_limit.html_429.title"),
            message: t("bipcarte.rate_limit.customer_menu")
          )
        )
      end

      # Polling disponibilité (F28, spec §3) : 30 GET / 60 s / jeton de table
      # (clé hachée), cache, :fail_open. Contrôlé avant les lookups ; le
      # polling normal (≤ 12/min) ne doit jamais être bloqué.
      def enforce_menu_availability_rate_limit
        response.headers["Cache-Control"] = "no-store"
        policy = RateLimit::Policies.fetch(:menu_availability)
        result = RateLimit::CacheLimiter.new(policy, key: params[:token]).check
        return if result.allowed?

        RateLimit::Responder.json_429(
          self,
          error: t("bipcarte.rate_limit.menu_availability"),
          retry_after: result.retry_after
        )
      end

      def table_not_found
        respond_to do |format|
          format.json { head :not_found }
          format.any { render "customer/menus/not_found", status: :not_found }
        end
      end
  end
end
