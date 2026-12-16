require "components/component_test_case"

module Admin
  class TesterKitchenAccessComponentTest < ComponentTestCase
    test "lien vers la cuisine en nouvel onglet, URL à copier et rappel de connexion" do
      render_inline(TesterKitchenAccessComponent.new(
        kitchen_path: "/kitchen",
        kitchen_url: "https://staging.bipcarte.fr/kitchen"
      ))

      assert_selector "section[aria-labelledby='tester-kitchen-title']"
      assert_selector "a[href='/kitchen'][target='_blank'][rel='noopener']", text: /Ouvrir la cuisine/
      assert_selector "code.tester-kitchen-url", text: "https://staging.bipcarte.fr/kitchen"
      assert_text "compte gérant"
    end
  end
end
