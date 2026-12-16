require "components/component_test_case"

module Ui
  class RateLimitedComponentTest < ComponentTestCase
    test "affiche le titre par défaut i18n et le message passé" do
      render_inline(RateLimitedComponent.new(message: "Trop de demandes. Merci de recharger la page."))

      assert_selector "main[role='alert']"
      assert_selector "h1", text: "Trop de requêtes"
      assert_text "Trop de demandes. Merci de recharger la page."
      assert_no_selector "a"
    end

    test "accepte un titre personnalisé" do
      render_inline(RateLimitedComponent.new(title: "Doucement", message: "Patientez."))

      assert_selector "h1", text: "Doucement"
      assert_text "Patientez."
    end

    test "rend un document HTML complet (doctype, lang fr-FR, charset, viewport, title)" do
      render_inline(RateLimitedComponent.new(message: "Patientez."))

      assert_includes rendered_content, "<!DOCTYPE html>"
      assert_includes rendered_content, "<html lang=\"fr-FR\">"
      assert_includes rendered_content, "<meta charset=\"utf-8\">"
      assert_includes rendered_content, "<meta name=\"viewport\" content=\"width=device-width,initial-scale=1\">"
      assert_includes rendered_content, "<title>Trop de requêtes</title>"
    end
  end
end
