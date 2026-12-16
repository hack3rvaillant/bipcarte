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

    test "GET #{path} est accessible sans session gérant et sans cookie" do
      get path

      assert_response :success
      assert_nil response.headers["Set-Cookie"]
    end
  end

  test "les pages légales ne déposent aucun cookie ni ne chargent aucun script tiers" do
    PAGES.each_key do |path|
      get path

      assert_response :success
      assert_nil response.headers["Set-Cookie"]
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

  test "le pied de page légal est un landmark contentinfo hors du main" do
    PAGES.each_key do |path|
      get path

      assert_response :success
      assert_select "main.legal-page footer.legal-footer", count: 0
      assert_select "body > footer.legal-footer", count: 1
    end
  end

  test "la landing renvoie vers les pages légales dans son pied de page sans être affectée par les styles légaux" do
    get "/"

    assert_response :success
    assert_select "footer.site-footer:not(.legal-footer)", count: 1
    assert_select "footer.site-footer.legal-footer", count: 0
    assert_select "footer.site-footer a[href='/mentions-legales']"
    assert_select "footer.site-footer a[href='/cgv']"
    assert_select "footer.site-footer a[href='/cgu']"
    assert_select "footer.site-footer a[href='/politique-confidentialite']"
    assert_select "footer.site-footer a[href='/cookies']"
  end

  test "la mention 30 jours des logs de commandes figure dans la politique de confidentialité" do
    get "/politique-confidentialite"

    assert_response :success
    assert_select "main.legal-page" do |els|
      text = els.first.text
      assert_includes text, "30 jours"
      assert_match(/aucune donnée personnelle/i, text)
    end
  end

  test "les mentions légales ne présentent pas la marque comme déposée auprès de l'INPI" do
    get "/mentions-legales"

    assert_response :success
    assert_no_match(/demande de dépôt auprès de l'INPI/, response.body)
    assert_match(/vérification d'antériorité.*est en cours/i, response.body)
  end

  test "les CGV ne présupposent pas des assurances souscrites" do
    get "/cgv"

    assert_response :success
    assert_no_match(/Les polices d'assurance souscrites par l'éditeur/, response.body)
    assert_match(/Le cas échéant, les polices d'assurance/i, response.body)
  end

  test "les pages publiques présentent /staff comme disponible (F26, COM-32/COM-34)" do
    %w[/cgu /cgv /cookies].each do |path|
      get path

      assert_response :success
      assert_no_match(/sera disponible/i, response.body)
      assert_match(%r{/staff}, response.body)
    end
  end

  test "les mentions légales décrivent le formulaire de démonstration actif au présent" do
    get "/mentions-legales"

    assert_response :success
    assert_no_match(/sera mis en ligne prochainement/, response.body)
    assert_match(/formulaire de demande de démonstration/i, response.body)
    assert_select "a[href='/#demo']"
  end

  test "la politique de confidentialité décrit le traitement du formulaire de démonstration actif" do
    get "/politique-confidentialite"

    assert_response :success
    assert_no_match(/Aucune donnée n'est collectée par ce formulaire/i, response.body)
    assert_no_match(/sera mis en ligne/i, response.body)
    assert_no_match(/lorsque le formulaire sera disponible/i, response.body)
    assert_select "main.legal-page" do |els|
      text = els.first.text
      assert_match(/Le formulaire « Je veux une démo » du site public collecte/, text)
      assert_includes text, "nom du restaurant"
      assert_includes text, "ville"
      assert_includes text, "consentement"
      assert_includes text, "art. 6.1.b"
      assert_includes text, "art. 6.1.f"
      assert_includes text, "3 ans"
      assert_includes text, "adresse de notification du service"
    end
  end

  test "les CGU et les CGV ne présentent plus le formulaire de démo comme futur" do
    [ "/cgu", "/cgv" ].each do |path|
      get path

      assert_response :success
      assert_no_match(/futur formulaire/i, response.body)
      assert_no_match(/sera disponible/i, response.body)
      assert_match(/formulaire de demande de démonstration/, response.body)
    end
  end

  test "les CGV publiques présentent un abonnement mensuel sans engagement sans durée initiale de 12 mois" do
    get "/cgv"

    assert_response :success
    assert_select "main.legal-page" do |els|
      text = els.first.text
      assert_includes text, "sans engagement"
      assert_no_match(/durée initiale de 12 mois/i, text)
    end
  end
end
