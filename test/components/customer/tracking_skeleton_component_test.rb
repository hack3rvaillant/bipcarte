require "components/component_test_case"

module Customer
  class TrackingSkeletonComponentTest < ComponentTestCase
    test "rend un squelette masqué par défaut avec un libellé accessible" do
      render_inline(TrackingSkeletonComponent.new)

      assert_selector ".order-skeleton[data-order-tracking-target='skeleton'][hidden]", visible: :all
      assert_selector ".order-skeleton .order-visually-hidden", text: "Chargement de votre commande…", visible: :all
      assert_selector ".order-skeleton-bar", minimum: 1, visible: :all
    end
  end
end
