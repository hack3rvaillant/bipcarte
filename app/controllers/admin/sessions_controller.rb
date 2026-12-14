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
      if (user = User.authenticate_by(params.permit(:email_address, :password)))
        start_new_session_for(user)
        redirect_to after_authentication_url
      else
        # Message générique : jamais d'indication sur l'existence de l'email (pas d'énumération).
        flash.now[:alert] = "Email ou mot de passe incorrect"
        render :new, status: :unprocessable_entity
      end
    end

    def destroy
      terminate_session
      redirect_to admin_login_path, status: :see_other
    end
  end
end
