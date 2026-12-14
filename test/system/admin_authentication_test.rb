require "application_system_test_case"

class AdminAuthenticationTest < ApplicationSystemTestCase
  test "visiter /admin redirige vers la connexion, se connecter puis se déconnecter" do
    visit "/admin"

    assert_current_path "/admin/login"
    assert_selector "h1", text: "Connexion"
    assert_selector ".login-card"
    assert_selector ".login-card .bip-input", count: 2

    fill_in "Email", with: users(:admin).email_address
    fill_in "Mot de passe", with: AuthenticationHelper::TEST_PASSWORD
    click_button "Se connecter"

    assert_current_path "/admin"
    assert_selector "h1", text: "Admin"
    assert_link "Carte", href: "/admin/menu"
    assert_link "Tables", href: "/admin/tables"

    click_button "Déconnexion"

    assert_current_path "/admin/login"
    assert_selector "h1", text: "Connexion"

    visit "/admin"
    assert_current_path "/admin/login"
  end
end
