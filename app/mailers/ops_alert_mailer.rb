# Email de secours du canal d'alerte ops (AlertNotifier), utilisé seulement si
# OPS_ALERT_WEBHOOK_URL n'est pas configuré et OPS_ALERT_EMAIL est renseigné.
# SMTP configuré par variables d'environnement uniquement (voir docs/ops/uptime.md).
class OpsAlertMailer < ApplicationMailer
  default from: -> { ENV["OPS_ALERT_FROM"].to_s.strip.presence || "alertes@bipcarte.fr" }

  def alert(to:, subject:, body:)
    mail(to: to, subject: subject, body: body)
  end
end
