require "application_system_test_case"

class KitchenScreenTest < ApplicationSystemTestCase
  test "l'écran cuisine est accessible et affiche son titre" do
    visit "/kitchen"

    assert_selector "h1", text: "Cuisine"
    assert_title "Cuisine — Bipcarte"
  end
end
