require "components/component_test_case"

module Ui
  class BannerComponentTest < ComponentTestCase
    test "ton erreur : role=alert et classe bip-banner--error" do
      render_inline(BannerComponent.new(tone: :error, title: "Échec", message: "Réessayez."))

      assert_selector ".bip-banner.bip-banner--error[role='alert']"
      assert_selector ".bip-banner__title", text: "Échec"
      assert_selector ".bip-banner__message", text: "Réessayez."
    end

    test "ton avertissement : role=status (pas d'annonce agressive)" do
      render_inline(BannerComponent.new(tone: :warn, message: "Connexion instable."))

      assert_selector ".bip-banner.bip-banner--warn[role='status']"
      assert_no_selector ".bip-banner__title"
    end

    test "tons info et succès : role=status" do
      render_inline(BannerComponent.new(tone: :info, message: "Import abandonné."))

      assert_selector ".bip-banner.bip-banner--info[role='status']"

      render_inline(BannerComponent.new(tone: :success, message: "Import publié."))

      assert_selector ".bip-banner.bip-banner--success[role='status']"
    end

    test "un ton inconnu retombe sur info et accepte des classes supplémentaires" do
      render_inline(BannerComponent.new(tone: :inconnu, message: "Info", classes: "ma-classe"))

      assert_selector ".bip-banner.bip-banner--info.ma-classe[role='status']"
    end
  end
end
