module Customer
  # Squelette de chargement du suivi client (COM-53) : affiché par le contrôleur
  # Stimulus `order-tracking` pendant un rechargement de la page de suivi, masqué
  # par défaut (le HTML arrive rendu côté serveur).
  class TrackingSkeletonComponent < ViewComponent::Base
  end
end
