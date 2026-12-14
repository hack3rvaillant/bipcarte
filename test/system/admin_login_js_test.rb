require "application_system_test_case"

# Connexion gérant avec JavaScript : le bouton « Afficher le mot de passe » bascule le champ
# entre type=password et type=text (confort de saisie, aucune logique métier).
class AdminLoginJsTest < ApplicationSystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 390, 844 ]

  test "afficher puis masquer le mot de passe" do
    visit "/admin/login"

    assert_selector ".login-card"
    assert_selector "input#password[type='password']", visible: :all

    click_button "Afficher le mot de passe"
    assert_selector "input#password[type='text']"
    assert_button "Masquer le mot de passe"

    click_button "Masquer le mot de passe"
    assert_selector "input#password[type='password']", visible: :all
  end
end
