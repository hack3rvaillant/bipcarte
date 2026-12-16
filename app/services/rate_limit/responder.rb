# frozen_string_literal: true

module RateLimit
  # Contrat HTTP commun des refus (spec §2.3) :
  # - 429 JSON : en-tête Retry-After + corps { error, retry_after } ;
  # - 429 HTML : en-tête Retry-After + rendu du template de l'écran (statut 429) ;
  # - 503 fail-closed : en-tête Retry-After + page générique i18n, sans
  #   redirection vers le login ni authentification silencieuse.
  module Responder
    module_function

    def set_retry_after(controller, retry_after)
      controller.response.headers["Retry-After"] = retry_after.to_i.to_s
    end

    def json_429(controller, error:, retry_after:)
      set_retry_after(controller, retry_after)
      controller.render json: { error: error, retry_after: retry_after.to_i },
                        status: :too_many_requests
    end

    def html_429(controller, retry_after:, template:, **render_options)
      set_retry_after(controller, retry_after)
      controller.render(template, status: :too_many_requests, **render_options)
    end

    # 429 HTML rendu par un ViewComponent (document complet, sans layout) :
    # utilisé par la page carte et l'enveloppe des espaces authentifiés.
    def component_429(controller, retry_after:, component:)
      set_retry_after(controller, retry_after)
      controller.render(component, status: :too_many_requests, layout: false)
    end

    def service_unavailable(controller, retry_after: nil)
      set_retry_after(controller, retry_after) if retry_after
      controller.render(Ui::RateLimitUnavailableComponent.new,
                        status: :service_unavailable, layout: false)
    end
  end
end
