require "application_system_test_case"

class DisplayScreenTest < ApplicationSystemTestCase
  test "l'écran d'appel des commandes prêtes est accessible" do
    visit "/display"

    assert_selector "h1", text: "Commandes prêtes"
    assert_title "Commandes prêtes — Bipcarte"
  end
end
