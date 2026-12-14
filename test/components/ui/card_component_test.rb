require "components/component_test_case"

module Ui
  class CardComponentTest < ComponentTestCase
    test "titre et sous-titre" do
      render_inline(CardComponent.new(title: "Table 7", subtitle: "Kebab du Coin"))

      assert_selector "section.rounded-lg.border.bg-bg.shadow-card.p-4"
      assert_selector "h3", text: "Table 7"
      assert_selector "p", text: "Kebab du Coin"
    end

    test "padding sm et lg" do
      render_inline(CardComponent.new(padding: :sm))
      assert_selector "section.p-3"

      render_inline(CardComponent.new(padding: :lg, classes: "mt-6"))
      assert_selector "section.p-6.mt-6"
    end

    test "corps passé en bloc" do
      render_inline(CardComponent.new(title: "Carte")) { "Texte du corps" }

      assert_text "Texte du corps"
    end
  end
end
