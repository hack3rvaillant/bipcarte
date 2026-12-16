require "components/component_test_case"

module Ui
  class RateLimitUnavailableComponentTest < ComponentTestCase
    test "affiche le titre et le message génériques i18n du 503" do
      render_inline(RateLimitUnavailableComponent.new)

      assert_selector "main[role='alert']"
      assert_selector "h1", text: "Service momentanément indisponible"
      assert_text "Le service est momentanément indisponible. Merci de réessayer dans quelques instants."
      assert_no_selector "a"
    end

    test "rend un document HTML complet (doctype, lang fr-FR, charset, viewport, title)" do
      render_inline(RateLimitUnavailableComponent.new)

      assert_includes rendered_content, "<!DOCTYPE html>"
      assert_includes rendered_content, "<html lang=\"fr-FR\">"
      assert_includes rendered_content, "<meta charset=\"utf-8\">"
      assert_includes rendered_content, "<meta name=\"viewport\" content=\"width=device-width,initial-scale=1\">"
      assert_includes rendered_content, "<title>Service momentanément indisponible</title>"
    end

    test "accepte un titre et un message personnalisés (429 HTML)" do
      render_inline(RateLimitUnavailableComponent.new(title: "Trop de requêtes", message: "Patientez."))

      assert_selector "main[role='alert']"
      assert_selector "h1", text: "Trop de requêtes"
      assert_text "Patientez."
      assert_no_selector "a"
      assert_includes rendered_content, "<title>Trop de requêtes</title>"
    end
  end
end
