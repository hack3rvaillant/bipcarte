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
  end
end
