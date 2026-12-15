require "components/component_test_case"

module Ui
  class NetworkBannerComponentTest < ComponentTestCase
    test "rend un bandeau d'erreur masqué, branché sur le contrôleur Stimulus" do
      render_inline(NetworkBannerComponent.new)

      assert_selector ".bip-banner.bip-banner--error.bip-network-banner[role='alert'][hidden]", visible: :all
      assert_selector "[data-controller='network-banner']", visible: :all
      assert_selector "button[data-action='network-banner#retry']", text: "Réessayer", visible: :all
    end
  end
end
