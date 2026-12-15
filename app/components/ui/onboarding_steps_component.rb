module Ui
  # Prochaines étapes de l'onboarding gérant (COM-128) : emplacements des CTA
  # « jeu de données de démo » (T2) et « Tester » (T3), livrés inactifs ici.
  class OnboardingStepsComponent < ViewComponent::Base
    attr_reader :restaurant

    def initialize(restaurant:)
      @restaurant = restaurant
    end
  end
end
