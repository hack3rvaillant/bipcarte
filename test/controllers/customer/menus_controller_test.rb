require "test_helper"

class CustomerMenusControllerTest < ActionDispatch::IntegrationTest
  setup do
    @restaurant = Restaurant.create!(name: "Kebab du Coin", slug: "bipcarte")
    @table = @restaurant.tables.create!(label: "Table 7", token: "table-12-abc123", active: true)
    @kebabs = @restaurant.categories.create!(name: "Kebabs", position: 0)
    @boissons = @restaurant.categories.create!(name: "Boissons", position: 1)

    @kebab = @restaurant.menu_items.create!(category: @kebabs, name: "Kebab classique", price_cents: 850,
      description: "Galette, dinde, crudités, sauce.", kcal: 620, labels: %w[halal],
      allergens: %w[gluten lait moutarde], station: "cuisine", position: 0, available: true)
    @taille = @kebab.option_groups.create!(name: "Taille", required: true, min_sel: 1, max_sel: 1, position: 0)
    @normal = @taille.options.create!(name: "Normal", price_delta_cents: 0, position: 0)
    @xxl = @taille.options.create!(name: "XXL", price_delta_cents: 250, position: 1)
    @supplements = @kebab.option_groups.create!(name: "Suppléments", required: false, min_sel: 0, max_sel: 2, position: 1)
    @cheddar = @supplements.options.create!(name: "Cheddar", price_delta_cents: 80, position: 0)
    @kebab_xxl = @restaurant.menu_items.create!(category: @kebabs, name: "Kebab XXL", price_cents: 1050,
      station: "cuisine", position: 1, available: true)
    @epuise = @restaurant.menu_items.create!(category: @kebabs, name: "Kebab épuisé", price_cents: 900,
      station: "cuisine", position: 2, available: false)
    @eau = @restaurant.menu_items.create!(category: @boissons, name: "Eau minérale", price_cents: 200,
      station: "bar", position: 0, available: true)
  end

  test "GET /r/:slug/t/:token rend la carte triée avec l'en-tête table et restaurant" do
    get "/r/bipcarte/t/table-12-abc123"

    assert_response :success
    assert_equal "text/html", response.media_type
    assert_select "main[data-slug=?][data-token=?]", "bipcarte", "table-12-abc123"
    assert_select "h1", "Carte"
    assert_select "title", /Carte/
    assert_select ".bip-appbar-sub", "Kebab du Coin"
    assert_select ".bip-table-pill", text: /Table 7/

    # Catégories triées (position, id) et plats disponibles triés (position, id)
    categories = css_select(".bip-cat-title").map(&:text)
    assert_equal [ "Kebabs", "Boissons" ], categories
    items = css_select("#category-#{@kebabs.id} .bip-dish-name").map(&:text)
    assert_equal [ "Kebab classique", "Kebab XXL" ], items
  end

  test "la carte utilise les composants du design system (.bip-*)" do
    get "/r/bipcarte/t/table-12-abc123"

    assert_response :success
    assert_select ".bip-app .bip-appbar"
    assert_select ".bip-catnav .bip-catpill", count: 2
    assert_select ".bip-menu .bip-dish", count: 3
    assert_select ".bip-dish .bip-dish-photo"
    assert_select ".bip-dish .bip-dish-meta .bip-price"
  end

  test "les plats indisponibles sont absents de la carte" do
    get "/r/bipcarte/t/table-12-abc123"

    assert_response :success
    assert_select ".bip-dish-name", text: "Kebab épuisé", count: 0
    assert_no_match(/Kebab épuisé/, response.body)
  end

  test "le prix est formaté en français et les infos de la fiche plat sont présentes" do
    get "/r/bipcarte/t/table-12-abc123"

    assert_response :success
    assert_select "#item-#{@kebab.id} .bip-price", "8,50 €"
    assert_select "#item-#{@eau.id} .bip-price", "2,00 €"

    assert_select "#item-#{@kebab.id} details" do
      assert_select ".bip-dish-desc", "Galette, dinde, crudités, sauce."
      assert_select ".bip-kcal", "620 kcal"
      assert_select ".bip-tag", text: "Halal"
      assert_select ".bip-allergens", /Gluten, Lait, Moutarde/
    end
  end

  test "404 propre pour un slug inconnu" do
    get "/r/inconnu/t/table-12-abc123"

    assert_response :not_found
    assert_select "h1", "Table introuvable"
    assert_select "title", /Table introuvable/
    assert_select ".bip-empty"
  end

  test "404 propre pour un token inconnu" do
    get "/r/bipcarte/t/token-inconnu"

    assert_response :not_found
    assert_select "h1", "Table introuvable"
  end

  test "404 propre pour une table inactive" do
    @table.update!(active: false)

    get "/r/bipcarte/t/table-12-abc123"

    assert_response :not_found
    assert_select "h1", "Table introuvable"
  end

  test "affiche les numéros des commandes actives de la table avec un lien vers le suivi" do
    recue = @restaurant.orders.create!(table: @table)
    prete = @restaurant.orders.create!(table: @table)
    prete.transition_to!("ready", actor: "staff")
    servie = @restaurant.orders.create!(table: @table)
    servie.transition_to!("served", actor: "staff")

    get "/r/bipcarte/t/table-12-abc123"

    assert_response :success
    assert_select ".bip-active-orders a", count: 2
    assert_select ".bip-active-orders a", text: recue.ticket_label
    assert_select ".bip-active-orders a[href=?]", "/r/bipcarte/o/#{recue.id}"
    assert_select ".bip-active-orders a", text: prete.ticket_label
    assert_select ".bip-active-orders a[href=?]", "/r/bipcarte/o/#{prete.id}"
    assert_select ".bip-active-orders a", text: servie.ticket_label, count: 0
  end

  test "n'affiche pas le bloc commandes en cours quand la table n'en a aucune" do
    @restaurant.orders.create!(table: @table).transition_to!("served", actor: "staff")

    get "/r/bipcarte/t/table-12-abc123"

    assert_response :success
    assert_select ".bip-active-orders", count: 0
  end

  test "échappe le HTML des noms et descriptions de plats (XSS)" do
    piege = @restaurant.menu_items.create!(category: @kebabs, name: "<script>alert(1)</script>",
      description: "<img src=x onerror=alert(2)>", price_cents: 500, station: "cuisine", available: true)

    get "/r/bipcarte/t/table-12-abc123"

    assert_response :success
    assert_no_match(/<script>alert\(1\)<\/script>/, response.body)
    assert_no_match(/<img src=x onerror/, response.body)
    assert_select "#item-#{piege.id} .bip-dish-name", text: "<script>alert(1)</script>"
  end

  test "la carte rend les groupes d'options de chaque plat (noms, obligatoire, min/max, deltas formatés)" do
    get "/r/bipcarte/t/table-12-abc123"

    assert_response :success
    assert_select "#item-#{@kebab.id} .bip-optgroup", count: 2

    assert_select "#item-#{@kebab.id} .bip-optgroup[data-group-id=?]", @taille.id do
      assert_select ".bip-optgroup-name", "Taille"
      assert_select ".bip-optgroup-req", "Obligatoire"
      assert_select ".bip-optgroup-hint", "1 choix"
      assert_select "input[type='radio']", count: 2
      assert_select ".bip-opt", count: 2
      assert_select ".bip-opt-delta", text: "0,00 €"
      assert_select ".bip-opt-delta", text: "+2,50 €"
      assert_select ".bip-opt-mark", count: 2
    end

    assert_select "#item-#{@kebab.id} .bip-optgroup[data-group-id=?]", @supplements.id do
      assert_select ".bip-optgroup-name", "Suppléments"
      assert_select ".bip-optgroup-req", count: 0
      assert_select ".bip-optgroup-hint", "Jusqu'à 2 choix"
      assert_select "input[type='checkbox'][data-max='2']", count: 1
      assert_select ".bip-opt-delta", text: "+0,80 €"
    end

    # Un plat sans options n'affiche aucun groupe d'options.
    assert_select "#item-#{@eau.id} .bip-optgroup", count: 0
  end

  test "chaque plat a un champ note limité à 140 caractères avec compteur" do
    get "/r/bipcarte/t/table-12-abc123"

    assert_response :success
    assert_select "#item-#{@kebab.id} textarea[name='note'][maxlength='140']", count: 1
    assert_select "#item-#{@kebab.id} .bip-counter", "0/140"
    assert_select "textarea[name='note'][maxlength='140']", count: @restaurant.menu_items.available.count
  end

  test "la barre panier flottante est rendue vide avec un total initial à 0,00 € et aucun bouton Commander actif" do
    get "/r/bipcarte/t/table-12-abc123"

    assert_response :success
    assert_select ".bip-cartbar"
    assert_select ".bip-cartbar .bip-cartbar-count", "0"
    assert_select ".bip-cartbar .bip-cartbar-total", "0,00 €"
    assert_select "#cart-drawer [data-cart-target='total']", "0,00 €"
    assert_select "#cart-drawer"
    # Aucune balise active de commande (le bouton « Commander » arrive avec T-08 / F06).
    assert_select "button, a, input[type='submit']", text: /Commander/, count: 0
    assert_select "form[method='post']", count: 0
  end

  test "carte vide : état vide explicite avec le nom du restaurant dans l'en-tête" do
    @restaurant.menu_items.destroy_all
    @restaurant.categories.destroy_all

    get "/r/bipcarte/t/table-12-abc123"

    assert_response :success
    assert_select ".bip-empty", text: /La carte n'est pas encore disponible/
    assert_select ".bip-appbar-sub", "Kebab du Coin"
    assert_select ".bip-cartbar"
  end

  test "aucune route POST n'est exposée sur la carte client" do
    routes_carte = Rails.application.routes.routes.select do |route|
      route.defaults[:controller] == "customer/menus"
    end
    assert routes_carte.any?
    assert_empty routes_carte.select { |route| route.verb.to_s.include?("POST") }

    post "/r/bipcarte/t/table-12-abc123"
    assert_response :not_found
  end

  test "pas de N+1 : le nombre de requêtes est borné malgré plusieurs catégories et plats" do
    3.times do |i|
      cat = @restaurant.categories.create!(name: "Catégorie #{i}", position: 10 + i)
      4.times do |j|
        @restaurant.menu_items.create!(category: cat, name: "Plat #{i}-#{j}", price_cents: 500 + j,
          station: "cuisine", position: j, available: true)
      end
    end

    # 7 requêtes fixes : restaurant, table active, catégories, plats disponibles (1 seule requête
    # pour tous les plats), groupes d'options (1 requête) et options (1 requête) pour tous les plats,
    # commandes actives de la table.
    assert_queries_count(7) do
      get "/r/bipcarte/t/table-12-abc123"
    end
    assert_response :success
  end

  test "une route sans token ne correspond à aucune page de carte" do
    get "/r/bipcarte/t"

    assert_response :not_found
  end
end
