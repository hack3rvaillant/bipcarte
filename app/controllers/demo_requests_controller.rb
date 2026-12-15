class DemoRequestsController < ApplicationController
  allow_unauthenticated_access
  layout "landing"

  before_action :enforce_rate_limit, only: :create

  def create
    @demo_request = DemoRequest.new(demo_request_params)

    # Honeypot rempli : succès factice, aucune écriture, aucun e-mail.
    if @demo_request.spam?
      return redirect_to_landing_success
    end

    if @demo_request.save
      notify_demo_request(@demo_request)
      redirect_to_landing_success
    else
      render "home/index", status: :unprocessable_entity
    end
  end

  private
    # Backpressure : 5 POST / 10 min / IP (politique :demo_request_ip du
    # registre, seuil inchangé, fail-open journalisé si le store est indisponible).
    # Comportement de refus inchangé : 303 vers /#demo + flash alert, + Retry-After.
    def enforce_rate_limit
      policy = RateLimit::Policies.fetch(:demo_request_ip)
      result = RateLimit::CacheLimiter.new(policy, key: request.remote_ip).check
      return if result.allowed?

      RateLimit::Responder.set_retry_after(self, result.retry_after)
      redirect_to root_path(anchor: "demo"), status: :see_other,
        alert: t("bipcarte.flash.demo_requests.rate_limited", email: helpers.landing_contact_email)
    end

    def demo_request_params
      params.require(:demo_request).permit(:restaurant_name, :city, :contact, :message, :consent, :site_web)
    end

    def redirect_to_landing_success
      redirect_to root_path(anchor: "demo"), status: :see_other, notice: t("bipcarte.flash.demo_requests.created")
    end

    # La demande est enregistrée AVANT la notification : un échec d'envoi ou
    # d'enqueue ne fait jamais échouer la requête et ne perd jamais la demande.
    def notify_demo_request(demo_request)
      recipient = ENV["DEMO_NOTIFICATION_EMAIL"].to_s.strip
      return if recipient.blank?

      DemoRequestMailer.notify(demo_request, to: recipient).deliver_later
    rescue => e
      Rails.logger.error("DemoRequest ##{demo_request.id} : notification non programmée (#{e.class}: #{e.message})")
    end
end
