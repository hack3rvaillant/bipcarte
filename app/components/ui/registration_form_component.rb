module Ui
  # Formulaire d'inscription self-service (COM-128) : un écran, nom du
  # restaurant, email, mot de passe + confirmation. Le slug est dérivé du nom
  # côté modèle, jamais exposé.
  class RegistrationFormComponent < ViewComponent::Base
    attr_reader :registration

    def initialize(registration:)
      @registration = registration
    end

    def field_error(attribute)
      registration.errors[attribute].first
    end
  end
end
