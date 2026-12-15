module Customer
  # Bannière plein écran « C'est prêt ! » du suivi client (F19, UI posée par
  # COM-53). Le son et la vibration sont déclenchés par le contrôleur Stimulus
  # `ready-alert`, après le premier geste utilisateur (politique autoplay) et
  # sans animation si `prefers-reduced-motion` est actif.
  class ReadyBannerComponent < ViewComponent::Base
    attr_reader :order

    def initialize(order:)
      @order = order
    end
  end
end
