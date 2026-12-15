require "application_system_test_case"

class AdminDashboardTest < ApplicationSystemTestCase
  test "le restaurateur ouvre le back-office admin" do
    ui_sign_in_as_admin
    visit "/admin"

    assert_selector "h1", text: "Admin"
    assert_title "Admin — Bipcarte"
    assert_selector "main#contenu"
    assert_link "Carte", href: "/admin/menu"
    assert_link "Tables", href: "/admin/tables"
    assert_link "Importer ma carte", href: "/admin/menu/imports/new"
  end

  test "la navigation admin marque l'onglet courant" do
    ui_sign_in_as_admin
    visit "/admin"

    assert_selector "header nav a[href='/admin'][aria-current='page']", text: "Tableau de bord"

    visit "/admin/menu"

    assert_selector "header nav a[href='/admin/menu'][aria-current='page']", text: "Carte"
  end

  test "les états vides du tableau de bord guident le gérant" do
    ui_sign_in_as_admin
    visit "/admin"

    assert_selector "[role='status']", text: "Aucune table active pour le moment"
    assert_selector "[role='status']", text: "Votre carte est vide"
    assert_selector "a.admin-shortcut--unavailable[href='/admin/tables']", text: "Voir la carte client"
    assert_no_selector "a.admin-shortcut[target='_blank']"
  end

  test "une table active ouvre la carte client depuis le tableau de bord" do
    restaurants(:bipcarte).tables.create!(label: "Table 4", token: "table-com58-sys", active: true)
    ui_sign_in_as_admin
    visit "/admin"

    assert_no_selector "[role='status']", text: "Aucune table active"
    assert_selector "a.admin-shortcut[href='/r/kebab-admin/t/table-com58-sys'][target='_blank']", text: "Voir la carte client"
  end

  test "les écrans admin secondaires s'affichent" do
    ui_sign_in_as_admin

    visit "/admin/menu"
    assert_selector "h1", text: "Carte"
  end
end
