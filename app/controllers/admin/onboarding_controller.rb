module Admin
  # Écran d'accueil du nouveau gérant après inscription : scopé au restaurant
  # de la session (`Current.restaurant`), jamais à un identifiant d'URL.
  class OnboardingController < BaseController
    def index
      summary = session.delete(:demo_seed_summary)
      @demo_seed_summary = DemoRestaurantSeeder::Result.new(**summary.symbolize_keys) if summary.present?
    end
  end
end
