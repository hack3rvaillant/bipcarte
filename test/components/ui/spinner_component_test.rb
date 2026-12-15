require "components/component_test_case"

module Ui
  class SpinnerComponentTest < ComponentTestCase
    test "label par défaut lisible par les lecteurs d'écran" do
      render_inline(SpinnerComponent.new)

      assert_selector "[role='status'] svg.size-6"
      assert_selector "[role='status'] span", text: "Chargement…"
      assert_no_selector "[role='status'] span.sr-only"
    end

    test "tailles sm, md et lg" do
      render_inline(SpinnerComponent.new(size: :sm))
      assert_selector "svg.size-4"

      render_inline(SpinnerComponent.new(size: :lg))
      assert_selector "svg.size-10"
    end

    test "label vide masque le texte visuellement (sr-only)" do
      render_inline(SpinnerComponent.new(label: "", classes: "ml-2"))

      assert_selector "[role='status'].ml-2 span.sr-only", text: "Chargement…"
    end
  end
end
