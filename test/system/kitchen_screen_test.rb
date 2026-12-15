require "application_system_test_case"

class KitchenScreenTest < ApplicationSystemTestCase
  setup do
    @restaurant = restaurants(:bipcarte)
    @table = @restaurant.tables.create!(label: "Table 7", token: "system-kitchen-token-7")
    @category = @restaurant.categories.create!(name: "Kebabs", position: 0)
    @kebab = @restaurant.menu_items.create!(category: @category, name: "Kebab classique", price_cents: 850,
      station: "cuisine", allergens: %w[gluten lait])
    @coca = @restaurant.menu_items.create!(category: @category, name: "Coca", price_cents: 250, station: "bar")
  end

  def create_order_with_items
    order = @restaurant.orders.create!(table: @table)
    round = order.order_rounds.create!
    round.order_items.create!(menu_item: @kebab, name_snapshot: "Kebab classique", unit_price_cents: 850, qty: 2,
      station: "cuisine", note: "Sans oignons",
      options_snapshot: [ { "group_name" => "Taille", "name" => "XXL", "price_delta_cents" => 250 } ])
    round.order_items.create!(menu_item: @coca, name_snapshot: "Coca", unit_price_cents: 250, qty: 1, station: "bar")
    order
  end

  test "l'écran cuisine est accessible et affiche son titre" do
    ui_sign_in_as_admin
    visit "/kitchen"

    assert_selector "h1", text: "Cuisine"
    assert_title "Cuisine — Bipcarte"
    assert_selector "header.kitchen-header img.kitchen-logo[alt='Bipcarte']"
    assert_selector "header.kitchen-header .kitchen-restaurant", text: @restaurant.name
    assert_selector ".kitchen-clock time"
    assert_selector ".kitchen-connection[hidden][aria-live='polite']", visible: :all
    assert_selector "main[data-controller='kitchen']"
    assert_selector "link[rel='stylesheet'][href*='components/kds']", visible: :all
  end

  test "la cuisine voit la commande avec numéro, table, tour, note et allergènes puis la fait avancer jusqu'à servie" do
    order = create_order_with_items

    ui_sign_in_as_admin
    visit "/kitchen"

    within "#kitchen_order_#{order.id}" do
      assert_text order.ticket_label
      assert_text "Table 7"
      assert_text "Tour 1"
      assert_text "Kebab classique"
      assert_text "XXL"
      assert_text "Sans oignons"
      assert_text "Gluten"
      assert_text "Lait"
    end

    click_button "En préparation"

    assert_current_path "/kitchen"
    assert_equal "preparing", order.reload.status
    assert_selector "#kitchen_column_preparing #kitchen_order_#{order.id}"

    click_button "Prête"

    assert_current_path "/kitchen"
    assert_equal "ready", order.reload.status
    assert_selector "#kitchen_column_ready #kitchen_order_#{order.id}"

    click_button "Servie / retirée"

    assert_current_path "/kitchen"
    assert_equal "served", order.reload.status
    assert_no_selector "#kitchen_order_#{order.id}", wait: 0
    within "#kitchen_board" do
      assert_no_text order.ticket_label
    end
  end

  test "la vue ticket imprimable ne montre que les lignes du poste demandé" do
    order = create_order_with_items
    round = order.order_rounds.first

    ui_sign_in_as_admin

    visit "/kitchen/tickets/#{round.id}?station=cuisine"

    assert_selector "main.ticket-sheet"
    assert_text @restaurant.name
    assert_text order.ticket_label
    assert_text "Table 7"
    assert_text "Tour 1"
    assert_text "Cuisine"
    assert_text "Kebab classique"
    assert_text "XXL"
    assert_text "Sans oignons"
    assert_text "Gluten"
    assert_text "À régler au comptoir"
    assert_no_text "Coca"

    visit "/kitchen/tickets/#{round.id}?station=bar"

    assert_text "Coca"
    assert_no_text "Kebab classique"
    assert_no_text "Sans oignons"
  end
end
