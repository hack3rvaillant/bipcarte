module Admin
  class SessionsController < ApplicationController
    layout "admin"

    allow_unauthenticated_access only: %i[new create]

    # Backpressure : 10 tentatives de connexion par IP et par tranche de 3 minutes,
    # la 11e répond 429 (protection anti-bourrage / anti-pulvérisation).
    rate_limit to: 10, within: 3.minutes, only: :create,
      with: -> { render :rate_limited, status: :too_many_requests }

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
      def authenticate(email_address, password)
        email_address = email_address.to_s.strip
        password = password.to_s
        return nil if email_address.blank? || password.blank?

        User.authenticate_by(email_address: email_address, password: password)
      end
  end
end
