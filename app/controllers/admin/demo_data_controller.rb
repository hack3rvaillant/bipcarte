module Admin
  # Injection du jeu de données de démo (T2 / COM-129) : toujours scopée au
  # restaurant de la session (`Current.restaurant`), jamais à un identifiant
  # d'URL (un `restaurant_id` ou `restaurant_slug` étranger ⇒ 404).
  class DemoDataController < BaseController
    rescue_from ActiveRecord::RecordInvalid, with: :render_seed_failure

    def create
      reject_foreign_restaurant!
      return if performed?

      policy = RateLimit::Policies.fetch(:demo_data)
      result = RateLimit::CacheLimiter.new(policy, key: current_restaurant.id).check
      unless result.allowed?
        RateLimit::Responder.component_429(
          self,
          retry_after: result.retry_after,
          component: Ui::RateLimitUnavailableComponent.new(
            title: t("bipcarte.rate_limit.html_429.title"),
            message: t("bipcarte.rate_limit.demo_data")
          )
        )
        return
      end

      outcome = DemoRestaurantSeeder.call(restaurant: current_restaurant)
      session[:demo_seed_summary] = outcome.to_h.stringify_keys

      if outcome.created_anything?
        redirect_to admin_onboarding_path, notice: t("bipcarte.flash.admin.demo_data.created")
      else
        redirect_to admin_onboarding_path, notice: t("bipcarte.flash.admin.demo_data.already_present")
      end
    end

    private
      # Un restaurant ne peut jamais initialiser les données d'un autre : toute
      # tentative de cibler un autre restaurant (paramètre explicite) ⇒ 404.
      def reject_foreign_restaurant!
        requested_id = params[:restaurant_id].presence
        if requested_id && requested_id.to_s != current_restaurant.id.to_s
          raise ActiveRecord::RecordNotFound
        end

        requested_slug = params[:restaurant_slug].presence
        if requested_slug && requested_slug.to_s != current_restaurant.slug
          raise ActiveRecord::RecordNotFound
        end
      end

      def render_seed_failure(_error)
        session.delete(:demo_seed_summary)
        redirect_to admin_onboarding_path, alert: t("bipcarte.flash.admin.demo_data.failed")
      end
  end
end
