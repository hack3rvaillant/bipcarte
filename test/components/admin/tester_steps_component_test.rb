require "components/component_test_case"

module Admin
  class TesterStepsComponentTest < ComponentTestCase
    test "affiche le mode d'emploi en 3 étapes" do
      render_inline(TesterStepsComponent.new)

      assert_selector "section[aria-labelledby='tester-steps-title']"
      assert_selector "h2#tester-steps-title", text: "Comment tester en 3 étapes"
      assert_selector "ol.tester-steps li", count: 3
      assert_selector "ol.tester-steps li", text: /Scannez le QR/
      assert_selector "ol.tester-steps li", text: /Ouvrez la cuisine/
      assert_selector "ol.tester-steps li", text: /Voyez la commande/
    end
  end
end
