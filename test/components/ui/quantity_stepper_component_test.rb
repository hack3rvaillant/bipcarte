require "components/component_test_case"

module Ui
  class QuantityStepperComponentTest < ComponentTestCase
    test "boutons ± et champ numérique accessibles" do
      render_inline(QuantityStepperComponent.new(name: "quantity", value: 2, min: 1, max: 9))

      assert_selector "div[role='group'][aria-label='Quantité']"
      assert_selector "button[aria-label='Diminuer la quantité']:not([disabled])", text: "−"
      assert_selector "button[aria-label='Augmenter la quantité']:not([disabled])", text: "+"
      assert_selector "input[type='number'][name='quantity'][id='quantity'][value='2'][min='1'][max='9']"
    end

    test "bouton − désactivé au minimum" do
      render_inline(QuantityStepperComponent.new(value: 1, min: 1))

      assert_selector "button[aria-label='Diminuer la quantité'][disabled]"
      assert_selector "button[aria-label='Augmenter la quantité']:not([disabled])"
    end

    test "bouton + désactivé au maximum" do
      render_inline(QuantityStepperComponent.new(value: 9, max: 9))

      assert_selector "button[aria-label='Augmenter la quantité'][disabled]"
    end

    test "disabled désactive tous les contrôles" do
      render_inline(QuantityStepperComponent.new(value: 1, min: 0, max: 9, disabled: true))

      assert_selector "button[disabled]", count: 2
      assert_selector "input[disabled]"
    end

    test "actions Stimulus transmises via data" do
      render_inline(QuantityStepperComponent.new(name: "qty", value: 1, data: { cart_target: "quantity" },
                                                 decrement_action: "cart#decrement", increment_action: "cart#increment"))

      assert_selector "button[aria-label='Diminuer la quantité'][data-cart-target='quantity'][data-action='cart#decrement']"
      assert_selector "button[aria-label='Augmenter la quantité'][data-cart-target='quantity'][data-action='cart#increment']"
      assert_selector "input[data-cart-target='quantity']"
    end
  end
end
