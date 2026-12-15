require "test_helper"

class LegalPagesRoutesTest < ActionDispatch::IntegrationTest
  test "GET /mentions-legales répond 200 avec la page complète" do
    get "/mentions-legales"

    assert_response :success
    assert_select "html[lang='fr-FR']", 1
    assert_select "h1", "Mentions légales"
    [
      "1. Éditeur du site",
      "2. Directeur de la publication",
      "3. Hébergeur",
      "4. Service décrit",
      "5. Propriété intellectuelle",
      "6. Liens hypertextes",
      "7. Données personnelles et cookies",
      "8. Responsabilité",
      "9. Droit applicable et juridiction",
      "10. Contact"
    ].each { |title| assert_select "h2", text: title }

    assert_includes response.body, "Information à venir"
    assert_no_match(/\[À COMPLÉTER/i, response.body)
  end

  test "GET /cgu répond 200 avec la page complète" do
    get "/cgu"

    assert_response :success
    assert_select "html[lang='fr-FR']", 1
    assert_select "h1", /Conditions générales d'utilisation/
    [
      "Article 1 — Accès au Service",
      "Article 10 — Droit applicable et litiges",
      "Article 11 — Contact"
    ].each { |title| assert_select "h2", text: title }

    assert_no_match(/\[À COMPLÉTER/i, response.body)
  end

  test "les cinq pages légales publiques répondent 200" do
    %w[
      /mentions-legales
      /cgu
      /cgv
      /politique-confidentialite
      /cookies
    ].each do |path|
      get path
      assert_response :success, "#{path} doit répondre 200"
    end
  end

  test "les liens du pied de page vers les pages légales fonctionnent" do
    get "/"

    assert_select "footer a[href='/mentions-legales']", text: "Mentions légales"
    assert_select "footer a[href='/cgv']", text: "CGV"
    assert_select "footer a[href='/cgu']", text: "CGU"
    assert_select "footer a[href='/politique-confidentialite']", text: "Politique de confidentialité"
    assert_select "footer a[href='/cookies']", text: "Cookies"
  end
end
