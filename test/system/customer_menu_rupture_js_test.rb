require "application_system_test_case"

# F28 — retrait à chaud (≤ 5 s) côté client avec JavaScript : la carte interroge
# l'endpoint de disponibilité (polling 3 s) et retire le plat devenu épuisé sans
# rechargement ; le panier local est purgé proprement et signalé.
class CustomerMenuRuptureJsTest < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 390, 844 ]

  setup do
    @restaurant = Restaurant.create!(name: "Kebab du Coin", slug: "bipcarte")
    @table = @restaurant.tables.create!(label: "Table 7", token: "table-12-abc123", active: true)
    @kebabs = @restaurant.categories.create!(name: "Kebabs", position: 0)
    @kebab = @restaurant.menu_items.create!(category: @kebabs, name: "Kebab classique", price_cents: 850,
      station: "cuisine", position: 0, available: true)
    @eau = @restaurant.menu_items.create!(category: @kebabs, name: "Eau minérale", price_cents: 200,
      station: "bar", position: 1, available: true)
  end

  test "plat passé épuisé : retiré de la carte et du panier en ≤ 5 s, signalé au client" do
    visit "/r/bipcarte/t/table-12-abc123"

    within "#item-#{@kebab.id}" do
      find("summary").click
      click_button "Ajouter"
    end
    within "#item-sheet-#{@kebab.id}" do
      click_button "Ajouter au panier"
    end
    assert_selector ".cart-toggle [data-cart-target='count']", text: "1"

    # Le gérant marque le plat épuisé (côté serveur).
    @kebab.update!(available: false)

    # ≤ 5 s (SLA F28) : le polling retire la fiche du plat et signale l'indisponibilité.
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    assert_no_selector "#item-#{@kebab.id}", wait: 6
    elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - started
    assert_operator elapsed, :<, 5, "retrait de la carte trop lent : #{elapsed.round(2)} s (SLA ≤ 5 s)"
    assert_selector "[data-menu-availability-target='notice']", text: /Kebab classique.*plus disponible/, wait: 2
    assert_selector ".cart-toggle [data-cart-target='count']", text: "0"

    find(".cart-toggle").click
    within "#cart-drawer" do
      assert_no_selector ".cart-line"
      assert_selector ".cart-error", text: /Kebab classique.*plus disponible et a été retiré de votre panier/
      assert_text "Votre panier est vide."
    end
  end

  # Non-régression revue Inès (constat 2) : le plat était disponible quand le client l'a
  # ajouté au panier, puis passe épuisé et la carte est rechargée. Le plat épuisé n'est
  # plus rendu dans le DOM : la réconciliation du panier local avec la liste complète des
  # plats disponibles (polling) doit tout de même purger la ligne et prévenir le client.
  test "plat déjà épuisé au chargement de la carte : le panier local est purgé au tick de polling" do
    visit "/r/bipcarte/t/table-12-abc123"

    within "#item-#{@kebab.id}" do
      find("summary").click
      click_button "Ajouter"
    end
    within "#item-sheet-#{@kebab.id}" do
      click_button "Ajouter au panier"
    end
    assert_selector ".cart-toggle [data-cart-target='count']", text: "1"

    @kebab.update!(available: false)
    page.refresh

    assert_no_selector "#item-#{@kebab.id}"
    assert_selector ".cart-toggle [data-cart-target='count']", text: "0", wait: 6

    find(".cart-toggle").click
    within "#cart-drawer" do
      assert_no_selector ".cart-line"
      assert_selector ".cart-error", text: /Kebab classique.*plus disponible et a été retiré de votre panier/
      assert_text "Votre panier est vide."
    end
  end

  test "plat remis en vente : la carte se recharge et affiche à nouveau le plat" do
    @kebab.update!(available: false)
    visit "/r/bipcarte/t/table-12-abc123"
    assert_no_selector "#item-#{@kebab.id}"

    @kebab.update!(available: true)

    # Le polling détecte la nouvelle disponibilité et recharge la carte.
    assert_selector "#item-#{@kebab.id} .item-name", text: "Kebab classique", wait: 6
  end
end
