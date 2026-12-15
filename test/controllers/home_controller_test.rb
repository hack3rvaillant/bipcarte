require "test_helper"

class HomeControllerTest < ActionDispatch::IntegrationTest
  test "GET / affiche la landing Bipcarte" do
    get "/"

    assert_response :success
    assert_equal "text/html", response.media_type
    assert_select "h1", "Vos clients commandent depuis leur table. Vous les appelez quand c'est prêt."
    assert_select "title", "Bipcarte — Commande à table par QR code, sans borne ni app"
    assert_includes response.body, "Commandez, on vous appelle."
  end

  test "GET / : accessibilité, langue, structure et identité Bipcarte" do
    get "/"

    assert_select "html[lang='fr-FR']"
    assert_select "h1", count: 1
    assert_select "a.skip-link[href='#contenu']"
    assert_select "main#contenu"
    assert_select "header a.brand img.brand-logo"
    assert_select "meta[name='theme-color'][content='#c2410c']"
    assert_select "link[rel='icon'][type='image/svg+xml'][href*='bipcarte-favicon']"
    assert_select "link[rel='apple-touch-icon'][href*='bipcarte-apple-touch-icon']"
  end
end
