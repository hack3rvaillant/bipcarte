require "application_system_test_case"

# COM-152 — bascule du mode de service depuis le tableau de bord admin par le
# gérant connecté ; effet immédiat sur le suivi client et l'écran /display.
class AdminServiceModeTest < ApplicationSystemTestCase
  setup do
    @restaurant = restaurants(:bipcarte)
    @restaurant.update!(service_mode: "comptoir")
  end

  test "le gérant bascule le mode de service depuis le tableau de bord et le change à tout moment" do
    ui_sign_in_as_admin
    visit "/admin"

    assert_selector "h3", text: "Mode de service"
    assert_selector ".admin-service-mode__current", text: "Mode actuel : Enlèvement au comptoir"
    assert_selector "input#service_mode_comptoir[checked]"
    assert_selector ".service-mode-notice", text: /immédiatement.*commandes en cours/

    choose "Service à table"
    click_button "Enregistrer le mode"

    assert_selector ".admin-service-mode__current", text: "Mode actuel : Service à table"
    assert_selector "input#service_mode_service_table[checked]"
    assert_equal "service_table", @restaurant.reload.service_mode

    choose "Enlèvement au comptoir"
    click_button "Enregistrer le mode"

    assert_selector ".admin-service-mode__current", text: "Mode actuel : Enlèvement au comptoir"
    assert_equal "comptoir", @restaurant.reload.service_mode
  end

  test "en service à table, le suivi client et /display n'appellent plus au comptoir" do
    @restaurant.update!(service_mode: "service_table")
    table = @restaurant.tables.create!(label: "Table 7", token: "system-service-table-7")
    order = @restaurant.orders.create!(table: table)
    order.transition_to!("preparing", actor: "staff")
    order.transition_to!("ready", actor: "staff")

    visit "/r/#{@restaurant.slug}/o/#{order.id}"
    assert_selector ".ready-banner-title", text: "C'est prêt, on vous apporte à table"
    assert_no_selector ".ready-banner-message--comptoir"

    visit "/display"
    assert_no_selector ".display-ready-order"
    assert_selector ".display-service-table", text: /Service à table — les commandes sont apportées en salle/
  end
end
