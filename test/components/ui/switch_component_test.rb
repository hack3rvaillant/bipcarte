require "components/component_test_case"

module Ui
  class SwitchComponentTest < ComponentTestCase
    test "interrupteur avec libellé et aide" do
      render_inline(SwitchComponent.new(name: "sold_out", label: "Épuisé aujourd'hui",
                                        hint: "Le plat reste visible mais ne peut plus être commandé."))

      assert_selector "label[for='sold-out']", text: "Épuisé aujourd'hui"
      assert_selector "input#sold-out[type='checkbox'][name='sold_out'][value='1'].peer.sr-only"
      assert_selector "input[aria-describedby='sold-out-hint']"
      assert_selector "p#sold-out-hint", text: "Le plat reste visible mais ne peut plus être commandé."
    end

    test "coché, désactivé et classes" do
      render_inline(SwitchComponent.new(name: "featured", label: "Mis en avant", checked: true,
                                        disabled: true, value: "on", classes: "extra"))

      assert_selector "div.extra"
      assert_selector "input[checked][disabled][value='on']"
      assert_selector "label.opacity-60"
    end
  end
end
