require "application_system_test_case"

class LegalPagesTest < ApplicationSystemTestCase
  test "un visiteur ouvre une page légale depuis le pied de page de la landing" do
    visit "/"

    within "footer.legal-footer" do
      click_link "Mentions légales"
    end

    assert_selector "h1", text: "Mentions légales"
    assert_text "Éditeur du site"

    within "footer.legal-footer" do
      click_link "CGV"
    end

    assert_selector "h1", text: "Conditions générales de vente"
    assert_text "Aucun paiement en ligne n'est inclus dans le service."
  end

  test "les pages CGU, confidentialité et cookies sont accessibles et reliées entre elles" do
    visit "/politique-confidentialite"
    assert_selector "h1", text: "Politique de confidentialité"
    assert_text "30 jours"

    within "footer.legal-footer" do
      click_link "CGU"
    end
    assert_selector "h1", text: "Conditions générales d'utilisation"

    within "footer.legal-footer" do
      click_link "Cookies"
    end
    assert_selector "h1", text: "Politique de cookies"
    assert_text "aucun cookie publicitaire"
  end
end
