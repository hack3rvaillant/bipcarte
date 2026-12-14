require "application_system_test_case"

class AdminDashboardTest < ApplicationSystemTestCase
  test "le restaurateur ouvre le back-office admin" do
    ui_sign_in_as_admin
    visit "/admin"

    assert_selector "h1", text: "Admin"
    assert_title "Admin — Bipcarte"
  end

  test "les écrans admin secondaires s'affichent" do
    ui_sign_in_as_admin

    visit "/admin/menu"
    assert_selector "h1", text: "Admin"

    visit "/admin/tables"
    assert_selector "h1", text: "Admin"
  end
end
