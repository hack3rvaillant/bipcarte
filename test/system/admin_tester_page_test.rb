require "application_system_test_case"

class AdminTesterPageTest < ApplicationSystemTestCase
  setup do
    @restaurant = restaurants(:bipcarte)
  end

  test "le gérant ouvre la page Tester depuis la navigation, injecte la démo et voit les QR de ses tables" do
    ui_sign_in_as_admin
    visit "/admin"

    within("nav.admin-nav") { click_link "Tester" }

    assert_current_path "/admin/tester"
    assert_selector "h1", text: "Tester"
    assert_text "Aucune table active"
    assert_button "Injecter un jeu de données de démo"

    click_button "Injecter un jeu de données de démo"
    assert_current_path "/admin/onboarding"

    within("nav.admin-nav") { click_link "Tester" }
    assert_current_path "/admin/tester"
    assert_selector "article.tester-table-card", count: 4
    assert_selector "article.tester-table-card svg", count: 4
    assert_link "Imprimer la planche QR (A4)", href: "/admin/tables/print"
    assert_selector "a[href='/kitchen'][target='_blank']"
    assert_text "/kitchen"
  end
end
