require "test_helper"

class LegalPagesTest < ActionDispatch::IntegrationTest
  test "GET /mentions-legales répond 200 avec le gabarit à trous" do
    get "/mentions-legales"

    assert_response :success
    assert_select "html[lang='fr']", 1
    assert_select "h1", "Mentions légales"
    [
      "1. Éditeur du site",
      "2. Directeur de la publication",
      "3. Hébergement",
      "4. Propriété intellectuelle",
      "5. Données personnelles (RGPD)",
      "6. Cookies et traceurs",
      "7. Liens externes / responsabilité",
      "8. Droit applicable"
    ].each { |title| assert_select "h2", text: title }

    [
      "[RAISON_SOCIALE]",
      "[HEBERGEUR_NOM]",
      "[DUREE_CONSERVATION_DEMANDES]",
      "[EMAIL_CONTACT]"
    ].each { |placeholder| assert_includes response.body, placeholder }
  end

  test "GET /cgu répond 200 avec le gabarit à trous" do
    get "/cgu"

    assert_response :success
    assert_select "html[lang='fr']", 1
    assert_select "h1", "Conditions générales d'utilisation"
    [
      "1. Objet",
      "2. Accès au site",
      "3. Description du service",
      "4. Obligations de l'utilisateur",
      "5. Propriété intellectuelle",
      "6. Données personnelles",
      "7. Responsabilité",
      "8. Modification des CGU",
      "9. Droit applicable et litiges"
    ].each { |title| assert_select "h2", text: title }

    assert_includes response.body, "[RAISON_SOCIALE]"
  end

  test "les liens du pied de page vers les pages légales fonctionnent" do
    get "/"

    assert_select "footer a[href='/mentions-legales']", text: "Mentions légales"
    assert_select "footer a[href='/cgu']", text: "CGU"
  end
end
