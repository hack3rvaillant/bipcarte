require "application_system_test_case"

# F28 — parcours gérant (rack_test) : bascule « épuisé » dans /admin/menu, disparition
# du plat sur la carte client au rechargement, remise en vente, et commande déjà passée
# toujours affichée côté client (les snapshots ne bougent pas).
class RuptureInstantaneeTest < ApplicationSystemTestCase
  setup do
    @restaurant = restaurants(:bipcarte)
    @table = @restaurant.tables.create!(label: "Table 7", token: "token-rupture-7", active: true)
    @category = @restaurant.categories.create!(name: "Kebabs", position: 0)
    @item = @restaurant.menu_items.create!(category: @category, name: "Kebab classique", price_cents: 850,
      station: "cuisine", position: 0, available: true)
  end

  test "le gérant bascule un plat épuisé : il disparaît de la carte client et revient après remise en vente" do
    # Commande déjà passée avant la bascule (le plat est disponible).
    result = PlaceOrder.new(table: @table, items: [ { "menu_item_id" => @item.id, "qty" => 1 } ]).call
    assert result.success?, result.error
    order = result.order

    # Côté client : le plat est visible avant la bascule.
    visit "/r/#{@restaurant.slug}/t/token-rupture-7"
    assert_selector "#item-#{@item.id} .item-name", text: "Kebab classique"

    # Le gérant marque le plat épuisé dans /admin/menu.
    ui_sign_in_as_admin
    click_link "Carte"
    assert_current_path "/admin/menu"
    within("#menu_item_#{@item.id}") do
      click_button "Marquer épuisé"
    end
    assert_current_path "/admin/menu"
    assert_text "Plat marqué épuisé."
    within("#menu_item_#{@item.id}") do
      assert_selector ".sold-out", text: "Épuisé"
      assert_button "Remettre en vente"
    end
    assert_not @item.reload.available

    # Carte client rechargée : le plat a disparu.
    visit "/r/#{@restaurant.slug}/t/token-rupture-7"
    assert_no_selector "#item-#{@item.id}"
    assert_no_text "Kebab classique"

    # La commande déjà passée reste intacte et lisible (aucune rupture rétroactive).
    visit "/r/#{@restaurant.slug}/o/#{order.id}"
    assert_selector ".order-ticket-label", text: "#001"
    item = order.order_rounds.first.order_items.first.reload
    assert_equal "Kebab classique", item.name_snapshot
    assert_equal 850, item.unit_price_cents

    # Le gérant remet le plat en vente : il réapparaît sur la carte client.
    visit "/admin/menu"
    within("#menu_item_#{@item.id}") do
      click_button "Remettre en vente"
    end
    assert_text "Plat remis en vente."
    assert @item.reload.available

    visit "/r/#{@restaurant.slug}/t/token-rupture-7"
    assert_selector "#item-#{@item.id} .item-name", text: "Kebab classique"
  end

  test "un plat épuisé n'est pas commandable : le POST de commande est refusé (422) sans créer de commande" do
    @item.update!(available: false)

    visit "/r/#{@restaurant.slug}/t/token-rupture-7"
    assert_no_selector "#item-#{@item.id}"

    result = PlaceOrder.new(table: @table, items: [ { "menu_item_id" => @item.id, "qty" => 1 } ]).call
    assert_not result.success?
    assert_match(/plus disponible/, result.error)
    assert_equal 0, @table.orders.count
  end
end
