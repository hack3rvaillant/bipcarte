module Ui
  # Page générique 429 renvoyée quand une politique de rate limiting `:cache`
  # (`:fail_open`) refuse la requête : page carte client et enveloppe des
  # espaces authentifiés (KDS, staff, back-office admin).
  # Document HTML complet, sans layout, message i18n (spec §2.3).
  class RateLimitedComponent < ViewComponent::Base
    def initialize(message:, title: nil)
      @message = message
      @title = title
    end

    def title
      @title || t("bipcarte.rate_limit.html_429.title")
    end

    def message
      @message
    end
  end
end
