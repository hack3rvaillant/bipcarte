class DemoRequestMailer < ApplicationMailer
  default from: ENV.fetch("DEMO_MAILER_FROM", "no-reply@bipcarte.fr")

  def notify(demo_request, to:)
    @demo_request = demo_request
    mail(to: to, subject: I18n.t("bipcarte.mailers.demo_request.subject", restaurant_name: demo_request.restaurant_name))
  end
end
