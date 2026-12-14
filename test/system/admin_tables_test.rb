require "application_system_test_case"

class AdminTablesTest < ApplicationSystemTestCase
  setup do
    @restaurant = Restaurant.create!(name: "Kebab du Coin", slug: "bipcarte")
  end

  test "le gérant se connecte, crée une table et ouvre la planche imprimable" do
    ui_sign_in_as_admin
    visit "/admin/tables"
    click_link "Nouvelle table"
    fill_in "Libellé", with: "Table 7"
    click_button "Créer la table"

    assert_text "Table 7"
    table = @restaurant.tables.find_by!(label: "Table 7")
    assert_text "/r/bipcarte/t/#{table.token}"

    click_link "Imprimer les QR (A4)"
    assert_current_path "/admin/tables/print"
    assert_text "Table 7 — Scannez pour commander"
    assert_text "Kebab du Coin"
    assert_selector "article.qr-label", count: 1
    assert_selector "article.qr-label svg", count: 1
  end

  test "désactiver une table la retire de la planche imprimable" do
    table = @restaurant.tables.create!(label: "Table 1", active: true)

    ui_sign_in_as_admin
    visit "/admin/tables/print"
    assert_text "Table 1 — Scannez pour commander"
    assert_selector "article.qr-label", count: 1

    visit "/admin/tables/#{table.id}/edit"
    uncheck "Table active"
    click_button "Enregistrer"

    assert_text "Inactive"
    visit "/admin/tables/print"
    assert_no_text "Table 1 — Scannez pour commander"
    assert_selector "article.qr-label", count: 0
  end

  test "sans session, la planche imprimable renvoie vers la connexion" do
    visit "/admin/tables/print"

    assert_current_path "/admin/login"
  end
end
