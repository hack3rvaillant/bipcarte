module Admin
  class SessionsController < ApplicationController
    layout "admin"

    allow_unauthenticated_access only: %i[new create]

    before_action :enforce_rate_limit, only: :create

    def new
    end

    def create
      # Ne jamais appeler authenticate_by avec des paramètres manquants ou vides :
      # il lèverait ArgumentError (500) au lieu d'un échec d'authentification propre.
      user = authenticate(params[:email_address], params[:password])

      if user
        start_new_session_for(user)
        redirect_to after_authentication_url
      else
        # Message générique : jamais d'indication sur l'existence de l'email (pas d'énumération).
        flash.now[:alert] = t("bipcarte.flash.admin.sessions.invalid_credentials")
        render :new, status: :unprocessable_entity
      end
    end

    def destroy
      terminate_session
      redirect_to admin_login_path, status: :see_other
    end

    private
      # Backpressure : 10 POST / 3 min / IP (politique :admin_login_ip du
      # registre RateLimit::Policies, seuil inchangé). Chaque POST compte,
      # succès inclus. Store indisponible ⇒ 503 fail-closed journalisé.
      def enforce_rate_limit
        policy = RateLimit::Policies.fetch(:admin_login_ip)
        result = RateLimit::CacheLimiter.new(policy, key: request.remote_ip).check
        return if result.allowed?

        if result.fail_closed?
          RateLimit::Responder.service_unavailable(self, retry_after: result.retry_after)
        else
          RateLimit::Responder.html_429(self, retry_after: result.retry_after, template: :rate_limited)
        end
      end

      def authenticate(email_address, password)
        email_address = email_address.to_s.strip
        password = password.to_s
        return nil if email_address.blank? || password.blank?

        User.authenticate_by(email_address: email_address, password: password)
      end
  end
end
