module Customer
  # Bannière plein écran « Commande #042 prête ! » (F19) affichée sur le suivi
  # quand la commande passe au statut ready (au chargement ou via Turbo Stream).
  # Le son et la vibration sont pilotés par le contrôleur Stimulus ready-alert.
  class ReadyBannerComponent < ViewComponent::Base
    attr_reader :order

    def initialize(order:)
      @order = order
    end
  end
end
