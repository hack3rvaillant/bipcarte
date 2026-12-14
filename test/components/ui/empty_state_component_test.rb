require "components/component_test_case"

module Ui
  class EmptyStateComponentTest < ComponentTestCase
    test "titre par défaut et icône" do
      render_inline(EmptyStateComponent.new)

      assert_selector "div.border-dashed"
      assert_text "Rien à afficher pour le moment"
      assert_selector "span[aria-hidden='true']", text: "🍽️"
    end

    test "description et action facultatives" do
      render_inline(EmptyStateComponent.new(title: "Aucune commande en cours", description: "Commandez depuis la carte.",
                                            icon: "📋", action_label: "Voir la carte", action_href: "/carte"))

      assert_text "Aucune commande en cours"
      assert_text "Commandez depuis la carte."
      assert_selector "a[href='/carte']", text: "Voir la carte"
    end

    test "pas de bouton sans href" do
      render_inline(EmptyStateComponent.new(title: "Vide", action_label: "Voir la carte"))

      assert_no_selector "a"
      assert_no_selector "button"
    end
  end
end
