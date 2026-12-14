require "application_system_test_case"

# Parcours cuisine sous Turbo JS (Selenium) : le clic staff doit mettre à jour
# l'écran même si le broadcast asynchrone n'a pas (encore) eu lieu — la réponse
# HTML de la requête (redirection 303 vers /kitchen + notice) suffit.
class KitchenTransitionJsTest < ApplicationSystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1024, 768 ]

  setup do
    @restaurant = restaurants(:bipcarte)
    @table = @restaurant.tables.create!(label: "Table 7", token: "js-transition-token-7")
    @category = @restaurant.categories.create!(name: "Kebabs", position: 0)
    @kebab = @restaurant.menu_items.create!(category: @category, name: "Kebab classique", price_cents: 850,
      station: "cuisine")
    @order = @restaurant.orders.create!(table: @table)
    round = @order.order_rounds.create!
    round.order_items.create!(menu_item: @kebab, name_snapshot: "Kebab classique", unit_price_cents: 850, qty: 1,
      station: "cuisine")
  end

  test "sous Turbo, cliquer En préparation déplace la carte et affiche la notice" do
    ui_sign_in_as_admin
    visit "/kitchen"

    assert_selector "#kitchen_column_received #kitchen_order_#{@order.id}"

    within "#kitchen_order_#{@order.id}" do
      click_button "En préparation"
    end

    assert_selector ".kitchen-notice", text: /Commande #{@order.ticket_label} : En préparation/
    assert_selector "#kitchen_column_preparing #kitchen_order_#{@order.id}"
    assert_no_selector "#kitchen_column_received #kitchen_order_#{@order.id}"
    assert_equal "preparing", @order.reload.status
  end
end
