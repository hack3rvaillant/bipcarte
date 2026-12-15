module Ui
  # Page générique 503 renvoyée quand une politique de rate limiting
  # `:fail_closed` ne peut pas vérifier le compteur (store indisponible).
  # Aucune redirection vers le login, aucune écriture, message i18n.
  class RateLimitUnavailableComponent < ViewComponent::Base
    def title
      t("bipcarte.rate_limit.service_unavailable.title")
    end

    def message
      t("bipcarte.rate_limit.service_unavailable.message")
    end
  end
end
