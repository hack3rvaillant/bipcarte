module Ui
  # Page dédiée « Essai terminé » (COM-130, essais de 14 jours expirés) :
  # affichée à la place de l'espace admin/cuisine (403) et de la carte client
  # (410). Le message s'adapte au contexte, sans donner accès aux données.
  class TrialExpiredComponent < ViewComponent::Base
    HEADING_KEY = "bipcarte.trial_expired.heading"
    HOME_KEY = "bipcarte.trial_expired.home"
    MESSAGE_KEYS = {
      admin: "bipcarte.trial_expired.messages.admin",
      kitchen: "bipcarte.trial_expired.messages.kitchen",
      staff: "bipcarte.trial_expired.messages.staff",
      customer: "bipcarte.trial_expired.messages.customer"
    }.freeze
    DEFAULT_MESSAGE_KEY = "bipcarte.trial_expired.messages.default"

    attr_reader :context

    def initialize(context: :admin)
      @context = context.to_sym
    end

    def message_key
      MESSAGE_KEYS.fetch(context, DEFAULT_MESSAGE_KEY)
    end
  end
end
