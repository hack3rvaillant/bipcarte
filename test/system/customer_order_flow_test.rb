require "application_system_test_case"

# Parcours client complet F06/F10 avec JavaScript (Stimulus + fetch + sessionStorage) :
# ajout d'un plat avec option + note → panier → « Commander » → écran de confirmation
# plein écran (numéro en très grand) → écran de suivi. Nécessite Chrome headless.
class CustomerOrderFlowTest < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 390, 844 ]

  setup do
    @restaurant = Restaurant.create!(name: "Kebab du Coin", slug: "bipcarte")
    @table = @restaurant.tables.create!(label: "Table 7", token: "table-12-abc123", active: true)
    @kebabs = @restaurant.categories.create!(name: "Kebabs", position: 0)
    @kebab = @restaurant.menu_items.create!(category: @kebabs, name: "Kebab classique", price_cents: 850,
      description: "Galette, dinde, crudités, sauce.", kcal: 620, station: "cuisine", position: 0)

    @taille = @kebab.option_groups.create!(name: "Taille", required: true, min_sel: 1, max_sel: 1, position: 0)
    @taille.options.create!(name: "Normal", price_delta_cents: 0, position: 0)
    @taille.options.create!(name: "XXL", price_delta_cents: 250, position: 1)

    @supplements = @kebab.option_groups.create!(name: "Suppléments", required: false, min_sel: 0, max_sel: 2, position: 1)
    @supplements.options.create!(name: "Cheddar", price_delta_cents: 80, position: 0)
  end

  def add_kebab_with_options
    visit "/r/bipcarte/t/table-12-abc123"

    within "#item-#{@kebab.id}" do
      find("summary").click
      click_button "Ajouter"
    end

    within "#item-sheet-#{@kebab.id}" do
      choose "XXL"
      check "Cheddar"
      fill_in "note-#{@kebab.id}", with: "Sans oignons"
      click_button "Ajouter au panier"
    end
  end

  test "commander : confirmation plein écran avec numéro #001, puis suivi avec statut Reçue" do
    add_kebab_with_options

    find(".cart-toggle").click
    within "#cart-drawer" do
      assert_button "Commander"
      click_button "Commander"
    end

    # Écran de confirmation plein écran.
    assert_selector "main.order-confirmation"
    assert_selector ".confirmation-ticket-number", text: "#001"
    assert_text "Commandez, on vous appelle."
    assert_text "à régler au comptoir"
    assert_selector ".confirmation-tagline", text: "Commandez, on vous appelle."

    # Numéro lisible à bout de bras : police très grande (mobile 360-390 px).
    taille_police = page.evaluate_script(
      "parseFloat(getComputedStyle(document.querySelector('.confirmation-ticket-number')).fontSize)"
    )
    assert_operator taille_police, :>=, 64

    # Le panier local est vidé après création réussie.
    panier_restant = page.evaluate_script(
      "window.sessionStorage.getItem('bipcarte:panier:v1:bipcarte:table-12-abc123')"
    )
    assert_nil panier_restant

    order = Order.last
    assert_equal 1, Order.count
    assert_equal "received", order.status
    assert_equal 1, order.order_rounds.first.order_items.count
    item = order.order_rounds.first.order_items.first
    assert_equal 1180, item.unit_price_cents
    assert_equal "Sans oignons", item.note

    # Lien vers le suivi.
    click_link "Voir le suivi"

    assert_current_path "/r/bipcarte/o/#{order.id}"
    assert_selector "h1", text: "Suivi de commande"
    assert_selector ".order-ticket-label", text: "#001"
    assert_selector ".order-status", text: "Reçue"
    assert_text "à régler au comptoir"
  end

  test "erreur serveur (plat indisponible) : panier conservé, message clair, bouton réactivé" do
    add_kebab_with_options
    find(".cart-toggle").click

    # Le plat devient épuisé entre l'ajout au panier et l'envoi.
    @kebab.update!(available: false)

    within "#cart-drawer" do
      click_button "Commander"
      assert_selector "[data-cart-error]", text: /disponible/
      assert_button "Commander", disabled: false
      assert_selector ".cart-line", text: "Kebab classique"
    end

    assert_equal 0, Order.count
    panier = page.evaluate_script(
      "window.sessionStorage.getItem('bipcarte:panier:v1:bipcarte:table-12-abc123')"
    )
    assert_includes panier, "Sans oignons"
  end
end
