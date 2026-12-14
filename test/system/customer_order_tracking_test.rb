require "application_system_test_case"

class CustomerOrderTrackingTest < ApplicationSystemTestCase
  test "le client suit sa commande depuis l'URL de suivi avec le numéro du ticket" do
    restaurant = Restaurant.create!(name: "Kebab du Coin", slug: "bipcarte")
    table = restaurant.tables.create!(label: "Table 7", token: "table-12-abc123", active: true)
    order = restaurant.orders.create!(table: table, ticket_number: 42)

    visit "/r/bipcarte/o/#{order.id}"

    assert_selector "h1", text: "Suivi de commande"
    assert_selector "main[data-slug='bipcarte'][data-order-id='#{order.id}']"
    assert_selector ".bip-tracking-head .bip-order-number", text: "#042"
    assert_title "Suivi de commande — Bipcarte"
  end
end
