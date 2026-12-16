module Ui
  # Page d'erreur générique du rate limiting (document HTML complet, sans
  # layout, aucune redirection vers le login, aucune écriture) :
  # - 503 `:fail_closed` (store indisponible) : titre et message i18n
  #   `bipcarte.rate_limit.service_unavailable.*` par défaut ;
  # - 429 HTML des surfaces `:cache` (`:fail_open`) : page carte client et
  #   enveloppe des espaces authentifiés (KDS, staff, back-office admin), avec
  #   `message:` et `title:` fournis par l'appelant (spec §2.3).
  class RateLimitUnavailableComponent < ViewComponent::Base
    def initialize(title: nil, message: nil)
      @title = title
      @message = message
    end

    def title
      @title || t("bipcarte.rate_limit.service_unavailable.title")
    end

    def message
      @message || t("bipcarte.rate_limit.service_unavailable.message")
    end
  end
end
