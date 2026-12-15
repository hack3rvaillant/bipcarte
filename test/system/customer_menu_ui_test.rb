require "application_system_test_case"

# Carte client — rendu 360 px et états interactifs (COM-52) : aucun débordement
# horizontal, cibles tactiles ≥ 44 px, aria-current des catégories, états
# visuels/ARIA du bottom sheet et états réseau/chargement.
class CustomerMenuUiTest < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 360, 800 ]

  setup do
    @restaurant = Restaurant.create!(name: "Kebab du Coin", slug: "bipcarte")
    @table = @restaurant.tables.create!(label: "Table 7", token: "table-12-abc123", active: true)
    @kebabs = @restaurant.categories.create!(name: "Kebabs", position: 0)
    @boissons = @restaurant.categories.create!(name: "Boissons", position: 1)
    @kebab = @restaurant.menu_items.create!(category: @kebabs, name: "Kebab classique", price_cents: 850,
      description: "Galette, dinde, crudités, sauce.", kcal: 620, labels: %w[halal], allergens: %w[gluten lait],
      station: "cuisine", position: 0, available: true)
    @taille = @kebab.option_groups.create!(name: "Taille", required: true, min_sel: 1, max_sel: 1, position: 0)
    @taille.options.create!(name: "Normal", price_delta_cents: 0, position: 0)
    @taille.options.create!(name: "XXL", price_delta_cents: 250, position: 1)
    @supplements = @kebab.option_groups.create!(name: "Suppléments", required: false, min_sel: 0, max_sel: 2, position: 1)
    @cheddar = @supplements.options.create!(name: "Cheddar", price_delta_cents: 80, position: 0)
    @supplements.options.create!(name: "Feta", price_delta_cents: 100, position: 1)
    @eau = @restaurant.menu_items.create!(category: @boissons, name: "Eau minérale", price_cents: 200,
      station: "bar", position: 0, available: true)
    # Contenu long pour rendre la carte défilable (aria-current au scroll).
    6.times do |i|
      @restaurant.menu_items.create!(category: @boissons, name: "Boisson #{i}", price_cents: 200,
        station: "bar", position: i + 1, available: true)
    end
  end

  test "360 px : aucun débordement horizontal et toutes les cibles tactiles font au moins 44 px" do
    visit "/r/bipcarte/t/table-12-abc123"

    debordement = page.evaluate_script("document.documentElement.scrollWidth - window.innerWidth")
    assert_operator debordement, :<=, 0, "débordement horizontal de #{debordement}px à 360px"

    tailles = page.evaluate_script(<<~JS)
      Array.from(document.querySelectorAll(".customer-menu a, .customer-menu button, .customer-menu summary"))
        .filter((el) => el.offsetParent !== null || el.matches("summary"))
        .map((el) => ({ label: el.textContent.trim().slice(0, 30), height: el.getBoundingClientRect().height }))
        .filter((entry) => entry.height < 44)
    JS
    assert_empty tailles, "cibles tactiles sous 44 px : #{tailles.inspect}"

    # Table lisible (≥ 18 px) et nom du restaurant en H1.
    table_px = page.evaluate_script("parseFloat(getComputedStyle(document.querySelector('.table-badge')).fontSize)")
    assert_operator table_px, :>=, 18
    assert_selector "h1.menu-restaurant-name", text: "Kebab du Coin"
  end

  test "catégories : le lien actif suit le défilement (aria-current)" do
    visit "/r/bipcarte/t/table-12-abc123"

    assert_selector ".category-link[aria-current='true']", count: 1, text: "Kebabs"

    page.execute_script("window.scrollTo(0, document.body.scrollHeight)")
    assert_selector ".category-link[aria-current='true']", count: 1, text: "Boissons"
  end

  test "bottom sheet : erreur ciblée sur le groupe obligatoire, compteur et état coché" do
    visit "/r/bipcarte/t/table-12-abc123"

    within "#item-#{@kebab.id}" do
      find("summary").click
      click_button "Ajouter"
    end

    sheet = find("#item-sheet-#{@kebab.id}")
    within sheet do
      click_button "Ajouter au panier"
    end

    # Le groupe obligatoire est signalé, l'erreur lui est reliée et le focus y est placé.
    assert_selector "#item-sheet-#{@kebab.id} .option-group--error"
    assert_selector "#item-sheet-#{@kebab.id} .option-group--error input[aria-invalid='true']", count: 2
    assert_selector "#item-sheet-#{@kebab.id} .option-group--error input[aria-describedby='sheet-error-#{@kebab.id}']"
    assert_selector "#item-sheet-#{@kebab.id} [data-cart-error]", text: /Taille.*1 choix minimum/
    focused_group = page.evaluate_script("document.activeElement.closest('.option-group')?.dataset.groupName")
    assert_equal "Taille", focused_group

    within sheet do
      choose "XXL"
      assert_selector ".option-group[data-group-name='Taille'] .option--checked", count: 1
      assert_selector ".option-group[data-group-name='Taille'] .option-group-count", text: "1/1"
      assert_no_selector ".option-group--error"

      check "Cheddar"
      assert_selector ".option-group[data-group-name='Suppléments'] .option-group-count", text: "1/2"
    end

    within sheet do
      click_button "Ajouter au panier"
    end
    assert_no_selector "#item-sheet-#{@kebab.id}[open]"
    assert_selector ".cart-toggle [data-cart-target='count']", text: "1"
  end

  test "panier : l'état vide propose de parcourir la carte et la mention comptoir est visible" do
    visit "/r/bipcarte/t/table-12-abc123"

    find(".cart-toggle").click
    within "#cart-drawer" do
      assert_text "Votre panier est vide."
      assert_text "À régler au comptoir"
      click_button "Parcourir la carte"
    end
    assert_no_selector "#cart-drawer[open]"
  end

  test "états réseau et chargement : bannière hors connexion, erreur et squelette masqué au turbo:load" do
    visit "/r/bipcarte/t/table-12-abc123"

    # Hors connexion : bannière réseau globale du layout (COM-67).
    page.execute_script(<<~JS)
      Object.defineProperty(navigator, "onLine", { configurable: true, get: () => false })
      window.dispatchEvent(new Event("offline"))
    JS
    assert_selector ".bip-network-banner", visible: :visible, text: /Connexion perdue/
    page.execute_script(<<~JS)
      Object.defineProperty(navigator, "onLine", { configurable: true, get: () => true })
      window.dispatchEvent(new Event("online"))
    JS
    assert_selector ".bip-network-banner", visible: :hidden

    # Chargement : le squelette apparaît pendant une navigation Turbo (> 150 ms)…
    assert_selector "[data-menu-status-target='loading']", visible: :hidden
    page.execute_script("document.dispatchEvent(new CustomEvent('turbo:before-fetch-request', { detail: { fetchOptions: { method: 'GET' } } }))")
    assert_selector "[data-menu-status-target='loading'] .bip-skeleton-stack[aria-label='Chargement de la carte…']",
                    visible: :visible, wait: 2

    # … et se masque après un vrai turbo:load (navigation Turbo.visit).
    page.execute_script("Turbo.visit('/r/bipcarte/t/table-12-abc123')")
    assert_selector "h1.menu-restaurant-name", text: "Kebab du Coin"
    assert_selector "[data-menu-status-target='loading']", visible: :hidden

    # Erreur de chargement d'une navigation Turbo.
    page.execute_script("document.dispatchEvent(new CustomEvent('turbo:fetch-request-error'))")
    assert_selector "[data-menu-status-target='networkError']", visible: :visible, text: /n'a pas pu être chargée/
    assert_button "Réessayer"
  end

  test "404 table : page brandée avec une action de nouveau scan" do
    visit "/r/inconnu/t/table-12-abc123"

    assert_selector ".not-found img[alt='Bipcarte']"
    assert_selector "h1", text: "Table introuvable"
    assert_button "Scanner à nouveau"
    assert_link "Retour à l'accueil", href: "/"
  end
end
