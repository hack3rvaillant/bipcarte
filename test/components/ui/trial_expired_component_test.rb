require "components/component_test_case"

module Ui
  class TrialExpiredComponentTest < ComponentTestCase
    test "rend la page Essai terminé avec le message du contexte et un retour à l'accueil" do
      render_inline(TrialExpiredComponent.new(context: :admin))

      assert_selector "main.trial-expired"
      assert_selector "h1", text: "Essai terminé"
      assert_selector "p", text: /essai de 14 jours est terminé/i
      assert_selector "a[href='/']", text: "Retour à l'accueil"
    end

    test "adapte le message au contexte cuisine et client" do
      render_inline(TrialExpiredComponent.new(context: :kitchen))
      assert_selector "p", text: /écran cuisine/i

      render_inline(TrialExpiredComponent.new(context: :customer))
      assert_selector "p", text: /carte n'est plus disponible/i
    end

    test "contexte inconnu : repli sur le message générique" do
      render_inline(TrialExpiredComponent.new(context: :inconnu))

      assert_selector "h1", text: "Essai terminé"
      assert_selector "p", text: /essai de 14 jours est terminé/i
    end
  end
end
