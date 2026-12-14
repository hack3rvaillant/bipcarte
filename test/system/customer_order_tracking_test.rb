require "application_system_test_case"

class CustomerOrderTrackingTest < ApplicationSystemTestCase
  setup do
    @restaurant = Restaurant.create!(name: "Kebab du Coin", slug: "bipcarte")
    @table = @restaurant.tables.create!(label: "Table 7", token: "table-12-abc123", active: true)
  end

  test "le client suit sa commande depuis l'URL de suivi" do
    order = @restaurant.orders.create!(table: @table)

    visit "/r/bipcarte/o/#{order.id}"

    assert_selector "h1", text: "Suivi de commande"
    assert_selector "main[data-slug='bipcarte'][data-order-id='#{order.id}']"
    assert_selector ".order-ticket-label", text: "#001"
    assert_selector ".order-status", text: "Reçue"
    assert_text "à régler au comptoir"
    assert_title "Suivi de commande — Bipcarte"
  end

  test "l'écran de confirmation plein écran affiche le numéro en très grand et le mot d'ordre" do
    order = @restaurant.orders.create!(table: @table)

    visit "/r/bipcarte/o/#{order.id}/confirmation"

    assert_selector ".confirmation-ticket-number", text: "#001"
    assert_selector ".confirmation-tagline", text: "Commandez, on vous appelle."
    assert_text "à régler au comptoir"
    assert_selector "a[href='/r/bipcarte/o/#{order.id}']", text: "Voir le suivi"
  end

  test "un slug inconnu renvoie une page 404" do
    order = @restaurant.orders.create!(table: @table)

    visit "/r/inconnu/o/#{order.id}"

    assert_selector "h1", text: "Commande introuvable"
  end
end
