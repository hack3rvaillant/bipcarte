require "components/component_test_case"

module Ui
  class CheckboxComponentTest < ComponentTestCase
    test "case cochée avec libellé et aide" do
      render_inline(CheckboxComponent.new(name: "allergens_checked", label: "Allergènes vérifiés",
                                          checked: true, hint: "Obligatoire avant mise en ligne."))

      assert_selector "label[for='allergens-checked']", text: "Allergènes vérifiés"
      assert_selector "input#allergens-checked[type='checkbox'][name='allergens_checked'][value='1'][checked]"
      assert_selector "input[aria-describedby='allergens-checked-hint']"
      assert_selector "p#allergens-checked-hint", text: "Obligatoire avant mise en ligne."
    end

    test "erreur reliée et classe danger" do
      render_inline(CheckboxComponent.new(name: "accept_terms", label: "J'accepte", error: "Cochez cette case."))

      assert_selector "input[aria-invalid='true'][aria-describedby='accept-terms-error']"
      assert_selector "p#accept-terms-error.text-danger", text: "Cochez cette case."
    end

    test "désactivé et requis" do
      render_inline(CheckboxComponent.new(name: "x", label: "X", disabled: true, required: true, classes: "extra"))

      assert_selector "div.extra"
      assert_selector "input[disabled][required]"
      assert_selector "label.opacity-60"
    end
  end
end
