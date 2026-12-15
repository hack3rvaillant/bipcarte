require "application_system_test_case"

class DisplayScreenTest < ApplicationSystemTestCase
  setup do
    @restaurant = restaurants(:bipcarte)
    @table = @restaurant.tables.create!(label: "Table 7", token: "system-display-token-7")
  end

  test "l'écran d'appel public affiche l'état vide et le nom du restaurant" do
    visit "/display"

    assert_selector "h1", text: "Commandes prêtes"
    assert_title "Commandes prêtes — Bipcarte"
    assert_selector ".display-restaurant-name", text: @restaurant.name
    assert_selector ".display-empty", text: "Aucune commande prête"
  end

  test "le numéro prêt s'affiche en grand puis disparaît après passage servie" do
    order = @restaurant.orders.create!(table: @table)
    order.transition_to!("preparing", actor: "staff")
    order.transition_to!("ready", actor: "staff")

    visit "/display"

    assert_selector ".display-ready-order[data-ticket-label='#{order.ticket_label}'] .display-ready-number",
      text: order.ticket_label
    assert_no_selector ".display-empty"

    order.transition_to!("served", actor: "staff")
    visit current_path

    assert_no_selector ".display-ready-order"
    assert_selector ".display-empty", text: "Aucune commande prête"
  end
end
