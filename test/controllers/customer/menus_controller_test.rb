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
    assert_select ".menu-restaurant-name", "Kebab du Coin"
    assert_select ".table-badge", "Table 7"

    # Catégories triées (position, id) et plats disponibles triés (position, id)
    categories = css_select(".menu-category h2").map(&:text)
    assert_equal [ "Kebabs", "Boissons" ], categories
    items = css_select("#category-#{@kebabs.id} .item-name").map(&:text)
    assert_equal [ "Kebab classique", "Kebab XXL" ], items
  end

  test "les plats indisponibles sont absents de la carte" do
    get "/r/bipcarte/t/table-12-abc123"

    assert_response :success
    assert_select ".item-name", text: "Kebab épuisé", count: 0
    assert_no_match(/Kebab épuisé/, response.body)
  end

  test "le prix est formaté en français et les infos de la fiche plat sont présentes" do
    get "/r/bipcarte/t/table-12-abc123"

    assert_response :success
    assert_select "#item-#{@kebab.id} .item-price", "8,50 €"
    assert_select "#item-#{@eau.id} .item-price", "2,00 €"

    assert_select "#item-#{@kebab.id} details" do
      assert_select ".item-description", "Galette, dinde, crudités, sauce."
      assert_select ".item-kcal", "620 kcal"
      assert_select ".item-label", text: "Halal"
      assert_select ".item-allergens", /Gluten, Lait, Moutarde/
    end
  end

  test "404 propre pour un slug inconnu" do
    get "/r/inconnu/t/table-12-abc123"

    assert_response :not_found
    assert_select "h1", "Table introuvable"
    assert_select "title", /Table introuvable/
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
    assert_select ".active-orders a", count: 2
    assert_select ".active-orders a", text: recue.ticket_label
    assert_select ".active-orders a[href=?]", "/r/bipcarte/o/#{recue.id}"
    assert_select ".active-orders a", text: prete.ticket_label
    assert_select ".active-orders a[href=?]", "/r/bipcarte/o/#{prete.id}"
    assert_select ".active-orders a", text: servie.ticket_label, count: 0
  end

  test "n'affiche pas le bloc commandes en cours quand la table n'en a aucune" do
    @restaurant.orders.create!(table: @table).transition_to!("served", actor: "staff")

    get "/r/bipcarte/t/table-12-abc123"

    assert_response :success
    assert_select ".active-orders", count: 0
  end

  test "échappe le HTML des noms et descriptions de plats (XSS)" do
    piege = @restaurant.menu_items.create!(category: @kebabs, name: "<script>alert(1)</script>",
      description: "<img src=x onerror=alert(2)>", price_cents: 500, station: "cuisine", available: true)

    get "/r/bipcarte/t/table-12-abc123"

    assert_response :success
    assert_no_match(/<script>alert\(1\)<\/script>/, response.body)
    assert_no_match(/<img src=x onerror/, response.body)
    assert_select "#item-#{piege.id} .item-name", text: "<script>alert(1)</script>"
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

    # 5 requêtes fixes : restaurant, table active, catégories, plats disponibles (1 seule requête
    # pour tous les plats, quel que soit leur nombre), commandes actives de la table.
    assert_queries_count(5) do
      get "/r/bipcarte/t/table-12-abc123"
    end
    assert_response :success
  end

  test "une route sans token ne correspond à aucune page de carte" do
    get "/r/bipcarte/t"

    assert_response :not_found
  end
end
