require "test_helper"

class LegalControllerTest < ActionDispatch::IntegrationTest
  PAGES = {
    "/mentions-legales" => [ "Mentions légales", "Éditeur du site" ],
    "/cgv" => [ "Conditions générales de vente", "Article 1" ],
    "/cgu" => [ "Conditions générales d'utilisation", "Article 1" ],
    "/politique-confidentialite" => [ "Politique de confidentialité", "30 jours" ],
    "/cookies" => [ "Politique de cookies", "strictement nécessaires" ]
  }.freeze

  PAGES.each do |path, (heading, excerpt)|
    test "GET #{path} répond 200 et affiche la page légale" do
      get path

      assert_response :success
      assert_equal "text/html", response.media_type
      assert_select "h1", /#{Regexp.escape(heading)}/
      assert_includes response.body, excerpt
    end

    test "GET #{path} n'affiche aucun crochet À COMPLÉTER ni balise brute" do
      get path

      assert_response :success
      assert_no_match(/\[À COMPLÉTER/i, response.body)
      assert_includes response.body, "/mentions-legales"
      assert_includes response.body, "/cgv"
      assert_includes response.body, "/cgu"
      assert_includes response.body, "/politique-confidentialite"
      assert_includes response.body, "/cookies"
    end

    test "GET #{path} est accessible sans session gérant" do
      get path

      assert_response :success
      assert_nil response.headers["Location"]
    end
  end

  test "les pages légales ne déposent aucun cookie de suivi et ne chargent aucun script tiers" do
    PAGES.each_key do |path|
      get path

      assert_response :success
      assert_no_match(%r{https?://(?!www\.cnil\.fr)[^"']*\.(js|css)}, response.body)
      assert_no_match(/google-analytics|googletagmanager|facebook|matomo|hotjar/i, response.body)
    end
  end

  test "les pages légales exposent le pied de page avec les cinq liens" do
    get "/mentions-legales"

    assert_select "footer.legal-footer a", count: 5
    assert_select "footer.legal-footer a[href='/mentions-legales']", text: "Mentions légales"
    assert_select "footer.legal-footer a[href='/cgv']", text: "CGV"
    assert_select "footer.legal-footer a[href='/cgu']", text: "CGU"
    assert_select "footer.legal-footer a[href='/politique-confidentialite']", text: "Politique de confidentialité"
    assert_select "footer.legal-footer a[href='/cookies']", text: "Cookies"
  end

  test "la landing renvoie vers les pages légales dans son pied de page" do
    get "/"

    assert_response :success
    assert_select "footer.legal-footer a[href='/mentions-legales']"
    assert_select "footer.legal-footer a[href='/cgv']"
    assert_select "footer.legal-footer a[href='/cgu']"
    assert_select "footer.legal-footer a[href='/politique-confidentialite']"
    assert_select "footer.legal-footer a[href='/cookies']"
  end

  test "la mention 30 jours des logs de commandes figure dans la politique de confidentialité" do
    get "/politique-confidentialite"

    assert_select "main.legal-page" do
      assert_includes response.body, "30 jours"
      assert_match(/aucune donnée personnelle/i, response.body)
    end
  end
end
