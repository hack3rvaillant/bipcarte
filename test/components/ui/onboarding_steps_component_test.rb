require "components/component_test_case"

module Ui
  class OnboardingStepsComponentTest < ComponentTestCase
    test "affiche les deux prochaines étapes avec des CTA inactifs" do
      restaurant = restaurants(:bipcarte)

      render_inline(OnboardingStepsComponent.new(restaurant: restaurant))

      assert_selector "h2", text: "Prochaines étapes"
      assert_selector "h3", text: "Essayer avec un jeu de données de démo"
      assert_selector "button[disabled]", text: "Injecter un jeu de données de démo"
      assert_selector "h3", text: "Tester une commande jusqu'à la cuisine"
      assert_selector "button[disabled]", text: "Tester"
      assert_no_selector "a[href]", text: "Tester"
    end
  end
end
