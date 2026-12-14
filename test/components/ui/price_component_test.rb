require "components/component_test_case"

module Ui
  class PriceComponentTest < ComponentTestCase
    test "formate les euros avec virgule et espace" do
      render_inline(PriceComponent.new(amount: 10.9))

      assert_selector "span.bip-nums.text-md", text: "10,90 €"
      assert_no_selector "span", text: "TTC"
    end

    test "mention TTC facultative" do
      render_inline(PriceComponent.new(amount: 24.5, size: :xl, ttc: true))

      assert_selector "span.text-2xl", text: "24,50 €"
      assert_selector "span.text-xs", text: "TTC"
    end

    test "classes supplémentaires" do
      render_inline(PriceComponent.new(amount: 5, classes: "ml-2"))

      assert_selector "span.bip-nums.ml-2"
    end
  end
end
