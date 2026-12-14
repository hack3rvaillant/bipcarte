require "application_system_test_case"

class CustomerOrderTrackingTest < ApplicationSystemTestCase
  test "le client suit sa commande depuis l'URL de suivi" do
    visit "/r/bipcarte/o/42"

    assert_selector "h1", text: "Suivi de commande"
    assert_selector "main[data-slug='bipcarte'][data-order-id='42']"
    assert_selector ".bip-tracking-head .bip-order-number", text: "#042"
    assert_title "Suivi de commande — Bipcarte"
  end
end
