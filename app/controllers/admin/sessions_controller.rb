module Admin
  class SessionsController < ApplicationController
    layout "admin"

    allow_unauthenticated_access only: %i[new create]

    before_action :enforce_ip_rate_limit, only: :create

    def new
    end

    def create
      account_limiter = login_account_limiter
      account_check = account_limiter.peek
      return respond_to_rate_limit(account_check) unless account_check.allowed?

      # Ne jamais appeler authenticate_by avec des paramètres manquants ou vides :
      # il lèverait ArgumentError (500) au lieu d'un échec d'authentification propre.
      user = authenticate(params[:email_address], params[:password])

      if user
        # Un succès ne consomme pas le compteur compte et le remet à zéro.
        account_limiter.reset
        # Essai expiré (COM-130) : refus avant toute création de session.
        if user.restaurant&.trial_expired?
          render_trial_expired(context: :admin, status: :forbidden)
        else
          start_new_session_for(user)
          redirect_to after_authentication_url
        end
      else
        # Un échec alimente le compteur compte (le compteur IP compte déjà ce POST).
        failure = account_limiter.record_event
        if failure.fail_closed?
          respond_to_rate_limit(failure)
        else
          # Message générique : jamais d'indication sur l'existence de l'email (pas d'énumération).
          flash.now[:alert] = t("bipcarte.flash.admin.sessions.invalid_credentials")
          render :new, status: :unprocessable_entity
        end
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
      def enforce_ip_rate_limit
        policy = RateLimit::Policies.fetch(:admin_login_ip)
        result = RateLimit::CacheLimiter.new(policy, key: request.remote_ip).check
        respond_to_rate_limit(result) unless result.allowed?
      end

      # Backpressure compte : 5 échecs / 15 min par email normalisé
      # (strip.downcase), clé hachée dans le store et les logs (jamais l'email
      # en clair), store indisponible ⇒ 503 fail-closed.
      def login_account_limiter
        policy = RateLimit::Policies.fetch(:admin_login_account)
        RateLimit::CacheLimiter.new(policy, key: normalized_email)
      end

      def normalized_email
        params[:email_address].to_s.strip.downcase
      end

      # 429 HTML identique pour le compteur IP et le compteur compte (même
      # statut, même vue, même message : pas d'énumération de compte) ;
      # 503 générique si le store est indisponible.
      def respond_to_rate_limit(result)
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
