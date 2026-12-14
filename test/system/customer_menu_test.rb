require "application_system_test_case"

class CustomerMenuTest < ApplicationSystemTestCase
  test "le client scanne le QR de sa table et arrive sur la carte" do
    visit "/r/bipcarte/t/table-12-abc123"

    assert_selector "h1", text: "Carte"
    assert_selector "main[data-slug='bipcarte'][data-token='table-12-abc123']"
    assert_title "Carte — Bipcarte"
  end

  test "la page carte est mobile-first avec le viewport configuré" do
    visit "/r/bipcarte/t/table-12-abc123"

    assert_selector "meta[name='viewport'][content='width=device-width,initial-scale=1']", visible: :all
  end
end
