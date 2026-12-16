module Admin
  # Page compte/paramètres (COM-130) : le gérant peut supprimer lui-même son
  # compte et toutes les données de son restaurant, après confirmation de son
  # mot de passe actuel. Toujours scopé sur Current.restaurant (aucun id
  # d'URL) ; la suppression est atomique (RestaurantPurge), puis déconnexion et
  # redirection vers la landing avec notice.
  #
  # Durcissements COM-148 : la confirmation du mot de passe est rate-limitée
  # (politique :admin_account_delete du registre RateLimit::Policies, 5
  # tentatives / 15 min / utilisateur, 429 HTML + Retry-After ou 503
  # fail-closed) ; une contrainte `restrict_with_error` qui ferait lever
  # ActiveRecord::RecordNotDestroyed est rendue en 422 + flash générique.
  class AccountsController < BaseController
    def show
      @restaurant = current_restaurant
      @user = Current.user
    end

    def destroy
      @restaurant = current_restaurant
      @user = Current.user

      return if enforce_delete_rate_limit

      unless @user.authenticate(params[:password].to_s)
        flash.now[:alert] = t("bipcarte.flash.admin.accounts.invalid_password")
        return render :show, status: :unprocessable_entity
      end

      RestaurantPurge.new(@restaurant).call
      terminate_session
      redirect_to root_path, notice: t("bipcarte.flash.admin.accounts.destroyed"), status: :see_other
    rescue ActiveRecord::RecordNotDestroyed
      # La purge est transactionnelle : si la destruction échoue (contrainte
      # restrict_with_error ou before_destroy bloquant), rien n'a été supprimé.
      # Réponse 422 générique, jamais de 500 ni de détail interne.
      flash.now[:alert] = t("bipcarte.flash.admin.accounts.destroy_failed")
      render :show, status: :unprocessable_entity
    end

    private
      # Backpressure : 5 tentatives / 15 min / utilisateur connecté (clé
      # user_id hachée par CacheLimiter), store indisponible ⇒ 503 fail-closed.
      # Renvoie true quand la requête a déjà été répondue (refus).
      def enforce_delete_rate_limit
        policy = RateLimit::Policies.fetch(:admin_account_delete)
        result = RateLimit::CacheLimiter.new(policy, key: Current.user.id).check
        return false if result.allowed?

        if result.fail_closed?
          RateLimit::Responder.service_unavailable(self, retry_after: result.retry_after)
        else
          RateLimit::Responder.component_429(
            self,
            retry_after: result.retry_after,
            component: Ui::RateLimitUnavailableComponent.new(
              title: t("bipcarte.rate_limit.html_429.title"),
              message: t("bipcarte.rate_limit.admin_account_delete")
            )
          )
        end
        true
      end
  end
end
