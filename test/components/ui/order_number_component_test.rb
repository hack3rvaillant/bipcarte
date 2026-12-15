require "components/component_test_case"

module Ui
  class OrderNumberComponentTest < ComponentTestCase
    test "pad le numéro sur 3 chiffres et l'annonce en aria-live" do
      render_inline(OrderNumberComponent.new(number: 42))

      assert_selector "div.bip-nums[aria-live='polite']"
      assert_selector ".select-all", text: "#042"
      assert_selector "span.text-primary-strong", text: "#042"
    end

    test "numéro déjà formaté ou non numérique conservé tel quel" do
      render_inline(OrderNumberComponent.new(number: "A12"))

      assert_selector ".select-all", text: "#A12"
    end

    test "mode sombre xl sans aria-live" do
      render_inline(OrderNumberComponent.new(number: "007", size: :xl, dark: true, label: "Prête", announce: false))

      assert_selector "div.bip-nums"
      assert_no_selector "[aria-live]"
      assert_selector "span.text-display-xl.text-accent", text: "#007"
      assert_selector "span.text-night-ink-soft", text: "Prête"
    end
  end
end
