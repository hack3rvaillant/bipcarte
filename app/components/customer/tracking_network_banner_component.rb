module Customer
  # Bannière « connexion perdue » du suivi client (COM-53). Masquée par défaut,
  # révélée par le contrôleur Stimulus `order-tracking` (événements `offline` et
  # erreurs de requête Turbo) ; la dernière valeur affichée est conservée.
  class TrackingNetworkBannerComponent < ViewComponent::Base
  end
end
