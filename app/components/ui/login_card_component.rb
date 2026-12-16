module Ui
  # Carte de connexion centrée (maquette 07) — logo Bipcarte, titre d'écran et
  # sous-titre, contenu libre dans le bloc (formulaire, message de rate-limit).
  class LoginCardComponent < ViewComponent::Base
    attr_reader :title, :subtitle

    def initialize(title:, subtitle: nil)
      @title = title
      @subtitle = subtitle
    end
  end
end
