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

  test "les pages publiques ne présentent ni /staff ni le formulaire de démo comme disponibles" do
    get "/cgu"
    assert_staff_always_conditional
    assert_match(/lorsqu'il sera disponible, <code>\/staff<\/code>/, response.body)

    get "/cgv"
    assert_staff_always_conditional

    get "/cookies"
    assert_staff_always_conditional

    get "/mentions-legales"
    assert_no_match(/permet de demander une démonstration/, response.body)
    assert_match(/formulaire de demande de démonstration sera mis en ligne prochainement/, response.body)

    get "/politique-confidentialite"
    assert_no_match(/Formulaire « Je veux une démo » :/, response.body)
    assert_match(/Lorsque le formulaire « Je veux une démo » sera mis en ligne/, response.body)
  end

  private

  def assert_staff_always_conditional
    occurrences = response.body.scan(/.{0,40}<code>\/staff<\/code>/)
    assert_not_empty occurrences
    occurrences.each do |context|
      assert_includes context, "sera disponible", "/staff doit être cité au conditionnel : #{context.inspect}"
    end
  end
end
