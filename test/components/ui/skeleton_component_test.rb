require "components/component_test_case"

module Ui
  class SkeletonComponentTest < ComponentTestCase
    test "rend un titre et le nombre de lignes demandées, annoncé en status" do
      render_inline(SkeletonComponent.new(lines: 3, label: "Analyse en cours…"))

      assert_selector ".bip-skeleton-stack[role='status'][aria-label='Analyse en cours…']"
      assert_selector ".bip-skeleton--title", count: 1
      assert_selector ".bip-skeleton--line", count: 3
      assert_no_selector ".bip-skeleton--photo"
    end

    test "avec photo, ajoute la vignette et la disposition en ligne" do
      render_inline(SkeletonComponent.new(photo: true))

      assert_selector ".bip-skeleton-stack.bip-skeleton-stack--row"
      assert_selector ".bip-skeleton--photo", count: 1
      assert_selector ".bip-skeleton--line", count: 2
    end

    test "borne le nombre de lignes entre 1 et 8" do
      render_inline(SkeletonComponent.new(lines: 0))
      assert_selector ".bip-skeleton--line", count: 1

      render_inline(SkeletonComponent.new(lines: 42))
      assert_selector ".bip-skeleton--line", count: 8
    end
  end
end
