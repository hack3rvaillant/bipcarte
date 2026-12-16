# Enveloppe des espaces authentifiés (T4, spec §3) : 300 requêtes / 60 s /
# utilisateur connecté, toutes méthodes confondues, toutes surfaces confondues
# (KDS, panier staff, back-office admin), cache, :fail_open journalisé.
#
# Le before_action est déclaré après require_authentication (inclus par
# ApplicationController) : une requête non authentifiée est redirigée vers le
# login sans exécuter ce contrôle, donc sans consommer le compteur utilisateur.
# La clé est l'identifiant de l'utilisateur connecté (jamais son email), hachée
# par RateLimit::CacheLimiter.
module AuthenticatedRateLimit
  extend ActiveSupport::Concern

  included do
    before_action :enforce_authenticated_rate_limit
  end

  private
    def enforce_authenticated_rate_limit
      policy = RateLimit::Policies.fetch(:authenticated_envelope)
      result = RateLimit::CacheLimiter.new(policy, key: Current.user.id).check
      return if result.allowed?

      RateLimit::Responder.component_429(
        self,
        retry_after: result.retry_after,
        component: Ui::RateLimitUnavailableComponent.new(
          title: t("bipcarte.rate_limit.html_429.title"),
          message: t("bipcarte.rate_limit.authenticated_envelope")
        )
      )
    end
end
