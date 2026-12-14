class DemoRequestMailer < ApplicationMailer
  default from: ENV.fetch("DEMO_MAILER_FROM", "no-reply@bipcarte.fr")

  def notify(demo_request, to:)
    @demo_request = demo_request
    mail(to: to, subject: "Nouvelle demande de démo — #{demo_request.restaurant_name}")
  end
end
