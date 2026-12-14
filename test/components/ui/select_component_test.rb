require "components/component_test_case"

module Ui
  class SelectComponentTest < ComponentTestCase
    test "options et valeur sélectionnée" do
      render_inline(SelectComponent.new(name: "station", label: "Poste",
                                        options: [ [ "Grillade", "grill" ], [ "Friture", "fry" ] ], selected: "grill"))

      assert_selector "label[for='station']", text: "Poste"
      assert_selector "select#station[name='station']"
      assert_selector "option[value='grill'][selected]", text: "Grillade"
      assert_selector "option[value='fry']:not([selected])", text: "Friture"
    end

    test "include_blank, hint et erreur" do
      render_inline(SelectComponent.new(name: "station", label: "Poste", options: { "Grillade" => "grill" },
                                        include_blank: "Choisir un poste", hint: "Obligatoire.", error: "Requis."))

      assert_selector "option[value='']", text: "Choisir un poste"
      assert_selector "select.border-danger[aria-invalid='true'][aria-describedby='station-hint station-error']"
      assert_selector "p#station-hint", text: "Obligatoire."
      assert_selector "p#station-error", text: "Requis."
    end

    test "requis, désactivé et classes" do
      render_inline(SelectComponent.new(name: "station", label: "Poste", required: true, disabled: true, classes: "extra"))

      assert_selector "select.extra[required][disabled]"
      assert_selector "label span.text-danger", text: "*"
    end
  end
end
