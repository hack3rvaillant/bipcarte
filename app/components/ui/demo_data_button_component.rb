module Ui
  # Bouton d'injection du jeu de données de démo (T2 / COM-129) : formulaire
  # POST vers /admin/demo_data (jeton CSRF fourni par button_to), bouton stylé
  # avec le design system. Utilisé sur l'onboarding et le tableau de bord admin.
  class DemoDataButtonComponent < ViewComponent::Base
    attr_reader :path

    def initialize(path:, label: nil)
      @path = path
      @label = label
    end

    def label
      @label || t("bipcarte.admin.demo_data.button_label")
    end
  end
end
