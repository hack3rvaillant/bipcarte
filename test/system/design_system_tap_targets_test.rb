require "application_system_test_case"

# Non-régression du piège « règle non-layerée > utilitaires Tailwind » (revue Inès) :
# `button { min-height: 44px }` dans `@layer base` doit céder devant `min-h-12`
# (48 px) sur les boutons du design system, tout en gardant 44 px sur les écrans
# non migrés (boutons button_to de l'admin). Mesure du style calculé dans Chrome.
class DesignSystemTapTargetsTest < ApplicationSystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 390, 844 ]

  setup do
    @restaurant = Restaurant.create!(name: "Kebab du Coin", slug: "bipcarte")
    @table = @restaurant.tables.create!(label: "Table 7", token: "table-12-abc123", active: true)
    @kebabs = @restaurant.categories.create!(name: "Kebabs", position: 0)
    @kebab = @restaurant.menu_items.create!(category: @kebabs, name: "Kebab classique", price_cents: 850,
      description: "Galette, dinde, crudités, sauce.", kcal: 620, station: "cuisine", position: 0)
  end

  test "les utilitaires min-h-* des boutons migrés priment sur le socle 44 px" do
    visit "/r/bipcarte/t/table-12-abc123"

    cart_height = computed_min_height(".cart-toggle")
    assert_equal 48, cart_height, "min-h-12 du bouton panier doit primer sur le socle 44 px"

    add_height = computed_min_height(".add-button")
    assert_equal 44, add_height, "min-h-11 du bouton Ajouter doit rester une cible ≥ 44 px"
  end

  test "les boutons non migrés (admin) conservent la cible tactile 44 px du socle" do
    admin_restaurant = users(:admin).restaurant
    category = admin_restaurant.categories.create!(name: "Kebabs", position: 0)
    item = admin_restaurant.menu_items.create!(category: category, name: "Kebab classique", price_cents: 850,
      description: "Galette, dinde, crudités, sauce.", kcal: 620, station: "cuisine", position: 0)

    ui_sign_in_as_admin
    visit "/admin/menu"

    assert_text "Carte"
    assert_button "Supprimer"
    assert_equal 44, computed_min_height("#menu_item_#{item.id} form.button_to button"),
      "les boutons button_to de l'admin non migré doivent garder min-height 44 px"
  end

  private

  def computed_min_height(selector)
    value = page.evaluate_script(<<~JS)
      (() => {
        const el = document.querySelector(#{selector.to_json})
        if (!el) throw new Error("sélecteur introuvable : " + #{selector.to_json})
        return getComputedStyle(el).minHeight
      })()
    JS
    value.to_f.round
  end
end
