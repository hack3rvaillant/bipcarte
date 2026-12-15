require "components/component_test_case"

module Customer
  class TrackingNetworkBannerComponentTest < ComponentTestCase
    test "rend une bannière d'erreur réseau masquée avec un bouton Réessayer" do
      render_inline(TrackingNetworkBannerComponent.new)

      assert_selector ".order-network-banner[role='alert'][data-order-tracking-target='networkBanner'][hidden]", visible: :all
      assert_selector ".order-network-text", text: "Connexion perdue. Votre commande reste affichée.", visible: :all
      assert_selector "button.order-retry-button[data-action='order-tracking#retry']", text: "Réessayer", visible: :all
    end
  end
end
