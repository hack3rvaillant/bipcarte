# Delivery method ActionMailer pour l'envoi applicatif via la Hostinger Mail API
# (COM-121, docs/ops/demo_mailbox.md). Les réglages (clé API, boîte, base URL)
# viennent de l'ENV ou de config.action_mailer.hostinger_mail_api_settings.
#
# Enregistrement après l'initialisation : le constant vient de app/lib (Zeitwerk)
# et n'est pas autoloadable au moment où les initializers classiques s'exécutent.
Rails.application.config.after_initialize do
  ActionMailer::Base.add_delivery_method :hostinger_mail_api, HostingerMailApiDelivery
end
