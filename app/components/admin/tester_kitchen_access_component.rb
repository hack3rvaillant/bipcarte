module Admin
  # Accès direct à la cuisine du restaurant (T3 / COM-131) : ouverture dans un
  # autre onglet, adresse absolue à copier sur un 2e appareil et rappel de se
  # connecter avec le compte gérant sur cet appareil.
  class TesterKitchenAccessComponent < ViewComponent::Base
    attr_reader :kitchen_path, :kitchen_url

    def initialize(kitchen_path:, kitchen_url:)
      @kitchen_path = kitchen_path
      @kitchen_url = kitchen_url
    end

    def button_classes
      Ui::ButtonComponent.button_classes(variant: :primary, size: :md)
    end
  end
end
