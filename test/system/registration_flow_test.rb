require "application_system_test_case"

class RegistrationSystemFlowTest < ApplicationSystemTestCase
  test "un prospect crée son restaurant depuis /inscription et arrive sur l'onboarding" do
    visit "/inscription"

    assert_selector "h1", text: "Créez votre restaurant sur Bipcarte"
    fill_in "Nom du restaurant", with: "Le Comptoir des Halles"
    fill_in "Email", with: "gerant@comptoir-halles.fr"
    fill_in "Mot de passe", with: "password123"
    fill_in "Confirmation du mot de passe", with: "password123"
    click_button "Créer mon restaurant"

    assert_current_path "/admin/onboarding"
    assert_selector "h1", text: "Bienvenue, Le Comptoir des Halles !"
    assert_selector "dd code", text: "le-comptoir-des-halles"
    assert_link "Ouvrir ma carte", href: "/admin/menu"
    assert_button "Injecter un jeu de données de démo"
    assert_selector "form[action='/admin/demo_data']"
    assert_link "Tester", href: "/admin/tester"
  end
end
