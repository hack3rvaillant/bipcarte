require "application_system_test_case"

class LandingPageTest < ApplicationSystemTestCase
  test "la landing Bipcarte affiche la promesse produit" do
    visit "/"

    assert_selector "h1", text: "Bipcarte"
    assert_text "Commandez, on vous appelle."
  end
end
