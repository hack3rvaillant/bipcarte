require "application_system_test_case"

# Interrupteur « Épuisé » (F28) avec JavaScript : bascule sans rechargement, badge + toast « Enregistré ✓ ».
class AdminMenuJsTest < ApplicationSystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1280, 900 ]

  setup do
    @restaurant = restaurants(:bipcarte)
    @category = @restaurant.categories.create!(name: "Kebabs", position: 0)
    @item = @restaurant.menu_items.create!(category: @category, name: "Kebab classique", price_cents: 850,
      position: 0, available: true, allergens: %w[gluten])
  end

  test "basculer épuisé sans rechargement avec toast Enregistré" do
    ui_sign_in_as_admin
    visit "/admin/menu"

    row = find("#menu_item_#{@item.id}")
    assert_no_selector "#menu_item_#{@item.id} .bip-out-badge"

    within(row) { find("label.bip-switch").click }
    assert_selector "[data-menu-editor-toast]:not([hidden])", text: "Enregistré ✓"
    assert_selector "#menu_item_#{@item.id} .bip-out-badge", text: "Épuisé"
    assert_not @item.reload.available

    within(row) { find("label.bip-switch").click }
    assert_no_selector "#menu_item_#{@item.id} .bip-out-badge"
    assert @item.reload.available
  end
end
