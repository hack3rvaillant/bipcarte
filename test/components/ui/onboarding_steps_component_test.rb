require "components/component_test_case"

module Ui
  class OnboardingStepsComponentTest < ComponentTestCase
    test "affiche les deux prochaines étapes avec leurs CTA actifs" do
      render_inline(OnboardingStepsComponent.new)

      assert_selector "h2", text: "Prochaines étapes"
      assert_selector "h3", text: "Essayer avec un jeu de données de démo"
      assert_selector "form[action='/admin/demo_data'] button[type='submit']", text: "Injecter un jeu de données de démo"
      assert_no_selector "button[disabled]", text: "Injecter un jeu de données de démo"
      assert_selector "h3", text: "Tester une commande jusqu'à la cuisine"
      assert_selector "a[href='/admin/tester']", text: "Tester"
      assert_no_selector "button[disabled]", text: "Tester"
    end
  end
end
