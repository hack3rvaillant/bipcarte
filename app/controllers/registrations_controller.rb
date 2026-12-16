class RegistrationsController < ApplicationController
  allow_unauthenticated_access

  before_action :redirect_if_authenticated
  before_action :enforce_rate_limit, only: :create

  def new
    @registration = Registration.new
  end

  def create
    @registration = Registration.new(registration_params)

    if @registration.save
      start_new_session_for(@registration.user)
      redirect_to admin_onboarding_path, status: :see_other
    else
      render :new, status: :unprocessable_entity
    end
  end

  private
    def redirect_if_authenticated
      redirect_to admin_root_path if authenticated?
    end

    # Backpressure : 5 POST / 10 min / IP (politique :registration_ip du
    # registre RateLimit::Policies, stockage cache, fail-open journalisé).
    # GET /inscription n'est pas compté. Refus : 429 HTML + Retry-After.
    def enforce_rate_limit
      policy = RateLimit::Policies.fetch(:registration_ip)
      result = RateLimit::CacheLimiter.new(policy, key: request.remote_ip).check
      return if result.allowed?

      RateLimit::Responder.html_429(self, retry_after: result.retry_after, template: :rate_limited)
    end

    def registration_params
      params.require(:registration).permit(:restaurant_name, :email_address, :password, :password_confirmation)
    end
end
