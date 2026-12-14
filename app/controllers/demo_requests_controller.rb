class DemoRequestsController < ApplicationController
  allow_unauthenticated_access
  layout "landing"

  SUCCESS_NOTICE = "Merci ! Votre demande est bien enregistrée. " \
    "Nous vous recontactons sous 1 jour ouvré au numéro ou à l'adresse indiqués. À très vite !"

  # Backpressure : 5 demandes de démo par IP et par tranche de 10 minutes.
  rate_limit to: 5, within: 10.minutes, only: :create,
    by: -> { request.remote_ip },
    with: -> {
      redirect_to root_path(anchor: "demo"), status: :see_other,
        alert: "Vous avez envoyé trop de demandes récemment. Réessayez dans quelques minutes ou écrivez-nous à #{helpers.landing_contact_email}."
    }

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
    def demo_request_params
      params.require(:demo_request).permit(:restaurant_name, :city, :contact, :message, :consent, :site_web)
    end

    def redirect_to_landing_success
      redirect_to root_path(anchor: "demo"), status: :see_other, notice: SUCCESS_NOTICE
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
