require "application_system_test_case"

# Parcours client avec JavaScript (Stimulus + sessionStorage) : bottom sheet d'options (F04),
# note par plat (F05) et panier local persistant. Nécessite un Chrome headless
# (driven_by :selenium) — contrairement au reste de la suite système en rack_test.
class CustomerCartJsTest < ActionDispatch::SystemTestCase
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
    @cheddar = @supplements.options.create!(name: "Cheddar", price_delta_cents: 80, position: 0)
    @feta = @supplements.options.create!(name: "Feta", price_delta_cents: 100, position: 1)
    @frites = @supplements.options.create!(name: "Oignons frits", price_delta_cents: 50, position: 2)
  end

  test "options + note + panier persistant après rechargement, total correct" do
    visit "/r/bipcarte/t/table-12-abc123"

    within "#item-#{@kebab.id}" do
      find("summary").click
      click_button "Ajouter"
    end

    sheet = find("#item-sheet-#{@kebab.id}")
    assert_selector "dialog#item-sheet-#{@kebab.id}[open]"

    # Un groupe obligatoire non satisfait bloque l'ajout avec un message clair.
    within sheet do
      click_button "Ajouter au panier"
      assert_selector "[data-cart-error]", text: /Taille.*1 choix minimum/
    end
    assert_selector "dialog#item-sheet-#{@kebab.id}[open]"

    # Choix d'une option obligatoire (radio) et d'un supplément (checkbox).
    within sheet do
      choose "XXL"
      check "Cheddar"
      fill_in "note-#{@kebab.id}", with: "Sans oignons"
      assert_selector ".note-counter", text: "12/140"
    end

    within sheet do
      click_button "Ajouter au panier"
    end
    assert_no_selector "dialog#item-sheet-#{@kebab.id}[open]"
    assert_selector ".cart-toggle", text: /Panier/
    assert_selector ".cart-toggle [data-cart-target='count']", text: "1"

    # Panier : (8,50 + 2,50 + 0,80) = 11,80 €.
    find(".cart-toggle").click
    assert_selector "#cart-drawer[open]"
    within "#cart-drawer" do
      assert_text "Kebab classique"
      assert_text "XXL"
      assert_text "Cheddar"
      assert_text "Sans oignons"
      assert_selector ".cart-total-value", text: "11,80 €"
    end

    # Rechargement : le panier survit via sessionStorage (clé par slug + token de table).
    page.refresh
    find(".cart-toggle").click
    within "#cart-drawer" do
      assert_text "Sans oignons"
      assert_selector ".cart-total-value", text: "11,80 €"
    end

    # Quantités ± et suppression de ligne.
    find("[data-cart-action='increment']").click
    assert_selector ".cart-total-value", text: "23,60 €"
    find("[data-cart-action='decrement']").click
    assert_selector ".cart-total-value", text: "11,80 €"
    find("[data-cart-action='remove']").click
    assert_selector ".cart-total-value", text: "0,00 €"
    assert_text "Votre panier est vide."
  end

  test "deux taps rapides sur Ajouter au panier n'ajoutent qu'une seule ligne" do
    visit "/r/bipcarte/t/table-12-abc123"

    within "#item-#{@kebab.id}" do
      find("summary").click
      click_button "Ajouter"
    end
    sheet = find("#item-sheet-#{@kebab.id}")
    within(sheet) { choose "Normal" }

    # Deux clics synchrones sur le bouton de soumission, avant que le sheet ne se referme.
    submit = find("#item-sheet-#{@kebab.id} .item-sheet-form button[type='submit']")
    page.execute_script("arguments[0].click(); arguments[0].click();", submit)

    assert_no_selector "#item-sheet-#{@kebab.id}[open]"
    assert_selector ".cart-toggle [data-cart-target='count']", text: "1"
    find(".cart-toggle").click
    within "#cart-drawer" do
      assert_selector "[data-cart-action='increment']", count: 1
    end
  end

  test "le focus revient au bouton d'ouverture à la fermeture du sheet" do
    visit "/r/bipcarte/t/table-12-abc123"

    within "#item-#{@kebab.id}" do
      find("summary").click
      click_button "Ajouter"
    end
    within "#item-sheet-#{@kebab.id}" do
      find(".sheet-actions button[data-action='cart#closeSheet']").click
    end

    assert_no_selector "#item-sheet-#{@kebab.id}[open]"
    focused = page.evaluate_script("document.activeElement.dataset.itemId")
    assert_equal @kebab.id.to_s, focused
  end

  test "les cases à cocher sont limitées à max_sel" do
    visit "/r/bipcarte/t/table-12-abc123"

    within "#item-#{@kebab.id}" do
      find("summary").click
      click_button "Ajouter"
    end
    sheet = find("#item-sheet-#{@kebab.id}")

    within sheet do
      choose "Normal"
      check "Cheddar"
      check "Feta"
      check "Oignons frits"
      assert_selector "[data-cart-error]", text: /Suppléments.*2 choix maximum/
    end
    # La 3e case est décochée automatiquement : 2 suppléments au maximum restent cochés.
    assert_selector "#item-sheet-#{@kebab.id} input[type='checkbox']:checked", count: 2
  end
end
