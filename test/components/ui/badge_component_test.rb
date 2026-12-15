require "components/component_test_case"

module Ui
  class BadgeComponentTest < ComponentTestCase
    test "ton neutre par défaut" do
      render_inline(BadgeComponent.new(label: "Neutre"))

      assert_selector "span.bg-surface-strong.text-ink-soft", text: "Neutre"
    end

    test "chaque ton a sa classe de couleur" do
      { primary: "bg-primary-soft", success: "bg-success-soft", warning: "bg-warning-soft",
        danger: "bg-danger-soft", info: "bg-info-soft" }.each do |tone, css_class|
        render_inline(BadgeComponent.new(label: "Tag", tone: tone))

        assert_selector "span.#{css_class}", text: "Tag"
      end
    end

    test "taille sm" do
      render_inline(BadgeComponent.new(label: "Petit", size: :sm))

      assert_selector "span.text-xs.px-2"
    end

    test "dot affiche une pastille colorée décorative" do
      render_inline(BadgeComponent.new(label: "Populaire", tone: :primary, dot: true))

      assert_selector "span.inline-block.size-2[aria-hidden='true'].bg-primary"
    end

    test "classes ajoute un hook de style à la pastille" do
      render_inline(BadgeComponent.new(label: "Halal", tone: :success, size: :sm, classes: "item-label"))

      assert_selector "span.item-label.rounded-full.bg-success-soft", text: "Halal"
    end
  end
end
