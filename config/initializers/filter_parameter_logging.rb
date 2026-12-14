# Be sure to restart your server when you modify this file.

# Configure parameters to be partially matched (e.g. passw matches password) and filtered from the log file.
# Use this to limit dissemination of sensitive information.
# See the ActiveSupport::ParameterFilter documentation for supported notations and behaviors.
Rails.application.config.filter_parameters += [
  :passw, :email, :secret, :token, :_key, :crypt, :salt, :certificate, :otp, :ssn, :cvv, :cvc,
  # Note libre client par plat (F05, `items[].note`) : saisie libre pouvant contenir une PII
  # ou une donnée de santé (allergie). Action Controller journalise les paramètres filtrés au
  # niveau info : sans ce filtre, la note part en clair dans les logs de production.
  :note
]
