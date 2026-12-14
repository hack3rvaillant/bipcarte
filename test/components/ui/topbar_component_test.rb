require "components/component_test_case"

module Ui
  class TopbarComponentTest < ComponentTestCase
    test "titre, sous-titre et sticky par défaut" do
      render_inline(TopbarComponent.new(title: "Carte", subtitle: "Kebab du Coin · Table 7"))

      assert_selector "header.sticky.top-0.bg-bg"
      assert_selector "p.truncate.text-lg", text: "Carte"
      assert_selector "p.truncate.text-sm", text: "Kebab du Coin · Table 7"
    end

    test "lien retour avec aria-label" do
      render_inline(TopbarComponent.new(title: "Suivi", back_href: "/carte", back_label: "Retour à la carte"))

      assert_selector "a[href='/carte'][aria-label='Retour à la carte']", text: "←"
      assert_selector "a.hover\\:bg-surface"
    end

    test "texte court à droite et hover sombre" do
      render_inline(TopbarComponent.new(title: "Cuisine", dark: true, back_href: "/kitchen", right: "3 en attente"))

      assert_selector "span.shrink-0.text-sm.font-semibold", text: "3 en attente"
      assert_selector "a.hover\\:bg-night-surface-2"
    end

    test "mode sombre non sticky et contenu en bloc" do
      render_inline(TopbarComponent.new(title: "Cuisine", dark: true, sticky: false)) do
        "3 en attente"
      end

      assert_selector "header.bg-night-surface"
      assert_no_selector "header.sticky"
      assert_selector "header", text: "3 en attente"
    end
  end
end
