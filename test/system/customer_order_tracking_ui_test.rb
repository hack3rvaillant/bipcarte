require "application_system_test_case"

# Suivi client — rendu 360 px et états interactifs (COM-53) : aucun débordement
# horizontal, numéro roi lisible et collant, cibles tactiles ≥ 44 px, états
# chargement / erreur réseau / prête.
class CustomerOrderTrackingUiTest < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 360, 800 ]

  setup do
    @restaurant = Restaurant.create!(name: "Kebab du Coin", slug: "bipcarte")
    @table = @restaurant.tables.create!(label: "Table 7", token: "table-12-abc123", active: true)
    @category = @restaurant.categories.create!(name: "Plats", position: 0)
    @menu_item = @restaurant.menu_items.create!(category: @category, name: "Menu Kebab",
      price_cents: 1090, station: "cuisine", position: 0, available: true)
  end

  test "360 px : numéro lisible, en-tête collant, aucun débordement et cibles tactiles ≥ 44 px" do
    order = seeded_order

    visit "/r/bipcarte/o/#{order.id}"

    debordement = page.evaluate_script("document.documentElement.scrollWidth - window.innerWidth")
    assert_operator debordement, :<=, 0, "débordement horizontal de #{debordement}px à 360px"

    sticky = page.evaluate_script("getComputedStyle(document.querySelector('.order-tracking-header')).position")
    assert_equal "sticky", sticky

    numero_px = page.evaluate_script("parseFloat(getComputedStyle(document.querySelector('.order-ticket-label')).fontSize)")
    assert_operator numero_px, :>=, 48, "numéro de commande trop petit (#{numero_px}px à 360px)"

    tailles = page.evaluate_script(<<~JS)
      Array.from(document.querySelectorAll(".order-tracking a, .order-tracking button"))
        .filter((el) => el.offsetParent !== null)
        .map((el) => ({ label: el.textContent.trim().slice(0, 30), height: el.getBoundingClientRect().height }))
        .filter((entry) => entry.height < 44)
    JS
    assert_empty tailles, "cibles tactiles sous 44 px : #{tailles.inspect}"

    assert_selector ".order-tracking-header .order-restaurant-name", text: "Kebab du Coin"
    assert_selector ".order-tracking-header .order-table-label", text: "Table 7"
    assert_selector ".order-status-region[aria-live='polite']"
    assert_selector "li.order-step", count: 3
    assert_selector "li.order-step--current[aria-current='step']", text: "Reçue"
    assert_selector ".order-payment-note", text: /À régler au comptoir/
  end

  test "chargement et coupure réseau : squelette et bannière avec Réessayer" do
    order = seeded_order

    visit "/r/bipcarte/o/#{order.id}"

    assert_selector ".order-skeleton", visible: :hidden
    assert_selector ".order-tracking-content", visible: :visible

    page.execute_script(<<~JS)
      document.dispatchEvent(new CustomEvent("turbo:before-visit", {
        detail: { url: window.location.href }
      }))
    JS
    assert_selector ".order-skeleton", visible: :visible
    assert_selector ".order-tracking-content", visible: :hidden

    # Visite Turbo annulée/relancée : le contenu doit être restauré.
    page.execute_script("document.dispatchEvent(new CustomEvent('turbo:visit'))")
    assert_selector ".order-skeleton", visible: :hidden
    assert_selector ".order-tracking-content", visible: :visible

    page.execute_script(<<~JS)
      document.dispatchEvent(new CustomEvent("turbo:before-visit", {
        detail: { url: window.location.href }
      }))
    JS
    assert_selector ".order-skeleton", visible: :visible
    page.execute_script("window.dispatchEvent(new Event('popstate'))")
    assert_selector ".order-skeleton", visible: :hidden
    assert_selector ".order-tracking-content", visible: :visible

    visit "/r/bipcarte/o/#{order.id}"
    page.execute_script("window.dispatchEvent(new Event('offline'))")
    assert_selector ".order-network-banner", visible: :visible, text: /Connexion perdue/
    assert_button "Réessayer"

    page.execute_script("window.dispatchEvent(new Event('online'))")
    assert_selector ".order-network-banner", visible: :hidden
  end

  test "commande prête : pastille Prête, étape courante et récapitulatif visibles" do
    order = seeded_order
    %w[preparing ready].each { |status| order.transition_to!(status, actor: "staff") }

    visit "/r/bipcarte/o/#{order.id}"

    assert_selector ".order-status--ready", text: "Prête"
    assert_selector "li.order-step--current[data-step='ready'][aria-current='step']", text: "Prête"
    assert_no_selector ".order-ready-banner"
    assert_selector ".order-ticket-label", visible: :visible, text: "#001"
    assert_selector ".order-payment-note", visible: :visible, text: /À régler au comptoir/
  end

  test "commande servie : message de fin et retour à la carte" do
    order = seeded_order
    %w[preparing ready served].each { |status| order.transition_to!(status, actor: "staff") }

    visit "/r/bipcarte/o/#{order.id}"

    assert_selector ".order-served-message", text: "Commande servie — merci !"
    assert_selector "a.order-add-button", text: "Commander autre chose"
    assert_no_selector ".order-payment-note"
  end

  test "commande introuvable : page 404 avec retour à l'accueil primaire et Réessayer secondaire" do
    visit "/r/bipcarte/o/999999"

    assert_selector ".order-error h1", text: "Commande introuvable"
    assert_selector "a.order-retry-button.order-retry-button--primary", text: "Retour à l'accueil"
    assert_selector "a.order-secondary-link", text: "Réessayer"
  end

  test "360 px : récapitulatif multi-tours complet sans débordement horizontal" do
    order = seeded_order
    round_two = order.order_rounds.create!(round_number: 2)
    round_two.order_items.create!(
      menu_item: @menu_item, name_snapshot: "Frites maison XXL", unit_price_cents: 450,
      qty: 2, station: "cuisine", note: "sans sel, sauce à part",
      options_snapshot: [ { "group_name" => "Sauce", "name" => "Samouraï" },
                          { "group_name" => "Boisson", "name" => "Coca-Cola zéro" } ]
    )

    visit "/r/bipcarte/o/#{order.id}"

    debordement = page.evaluate_script("document.documentElement.scrollWidth - window.innerWidth")
    assert_operator debordement, :<=, 0, "débordement horizontal de #{debordement}px à 360px"

    assert_selector ".order-recap-line", count: 2
    assert_selector ".order-recap-line", text: /Tour 1/
    assert_selector ".order-recap-line", text: /Tour 2/
    assert_selector ".order-recap-total", text: /19,90 €/
  end

  private

    def seeded_order
      order = @restaurant.orders.create!(table: @table)
      round = order.order_rounds.create!(round_number: 1)
      round.order_items.create!(
        menu_item: @menu_item, name_snapshot: "Menu Kebab", unit_price_cents: 1090,
        qty: 1, station: "cuisine", note: "sans oignons",
        options_snapshot: [ { "group_name" => "Taille", "name" => "Blanche", "price_delta_cents" => 0 } ]
      )
      order
    end
end
