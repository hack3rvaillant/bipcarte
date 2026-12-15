class DemoRequestMailer < ApplicationMailer
  # Garde-fou staging (COM-147) : en staging (STAGING_PROTECTED=true), la
  # notification de demande de démo part TOUJOURS vers demo@bipcarte.fr et son
  # sujet est préfixé [STAGING] — quoi que contienne DEMO_NOTIFICATION_EMAIL.
  # Hors staging (production réelle, dev, test) : comportement inchangé.
  STAGING_RECIPIENT = "demo@bipcarte.fr"
  STAGING_SUBJECT_PREFIX = "[STAGING] "

  default from: ENV.fetch("DEMO_MAILER_FROM", "no-reply@bipcarte.fr")

  def notify(demo_request, to: nil)
    @demo_request = demo_request
    mail(to: self.class.delivery_recipient(to), subject: self.class.delivery_subject(demo_request))
  end

  class << self
    def staging?
      ENV["STAGING_PROTECTED"] == "true"
    end

    # Seule source de vérité du destinataire : figé en staging, sinon `to:`
    # puis DEMO_NOTIFICATION_EMAIL. nil/blank = pas d'envoi.
    def delivery_recipient(to = nil)
      return STAGING_RECIPIENT if staging?

      to.to_s.strip.presence || ENV["DEMO_NOTIFICATION_EMAIL"].to_s.strip.presence
    end

    def delivery_subject(demo_request)
      subject = I18n.t("bipcarte.mailers.demo_request.subject", restaurant_name: demo_request.restaurant_name)
      staging? ? "#{STAGING_SUBJECT_PREFIX}#{subject}" : subject
    end
  end
end
