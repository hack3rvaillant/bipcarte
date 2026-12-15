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

  test "les écrans admin secondaires s'affichent" do
    ui_sign_in_as_admin

    visit "/admin/menu"
    assert_selector "h1", text: "Carte"
  end
end
