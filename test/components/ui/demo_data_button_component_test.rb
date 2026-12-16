require "components/component_test_case"

module Ui
  class DemoDataButtonComponentTest < ComponentTestCase
    test "affiche un formulaire POST vers le endpoint avec le libellé i18n" do
      render_inline(DemoDataButtonComponent.new(path: "/admin/demo_data"))

      assert_selector "form[action='/admin/demo_data'][method='post']"
      assert_selector "form[action='/admin/demo_data'] button[type='submit']",
        text: "Injecter un jeu de données de démo"
      assert_no_selector "button[disabled]"
    end

    test "accepte un libellé personnalisé" do
      render_inline(DemoDataButtonComponent.new(path: "/admin/demo_data", label: "Injecter"))

      assert_selector "button[type='submit']", text: "Injecter"
    end
  end
end
