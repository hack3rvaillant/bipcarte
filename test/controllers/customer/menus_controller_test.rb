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
    assert_select "h1.menu-restaurant-name", "Kebab du Coin"
    assert_select "title", /Carte/
    assert_select ".menu-kicker", "Carte"
    assert_select ".menu-brand-motto", "Commandez, on vous appelle."
    assert_select ".menu-brand img[alt='Bipcarte']", count: 1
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
      assert_select ".item-kcal-summary", "620 kcal"
      assert_select ".item-label", text: "Halal"
      assert_select ".item-allergens-title", /Allergènes/
      assert_select ".item-allergens", /Gluten, Lait, Moutarde/
      assert_select ".item-chevron[aria-hidden='true']", count: 1
    end
  end

  test "la photo et le prix d'un plat ne sont rendus qu'une seule fois" do
    @kebab.update!(photo_url: "https://exemple.test/kebab.jpg")
    get "/r/bipcarte/t/table-12-abc123"

    assert_response :success
    assert_select "#item-#{@kebab.id} img.item-photo", count: 1
    assert_select "#item-#{@kebab.id} .item-detail-photo", count: 0
    assert_select "#item-#{@kebab.id} .item-price", count: 1
    assert_select "#item-#{@kebab.id} .item-detail-price", count: 0
  end

  test "la navigation catégories est collante et laisse aria-current au contrôleur Stimulus" do
    get "/r/bipcarte/t/table-12-abc123"

    assert_response :success
    assert_select "nav.menu-categories.sticky[aria-label='Catégories']" do
      assert_select "a.category-link[data-menu-categories-target='link']", count: 2
      # Pas d'état actif codé en dur côté serveur : menu_categories_controller le pose
      # au connect()/au scroll (l'URL peut porter un #category-… d'une autre catégorie).
      assert_select "a.category-link[aria-current]", count: 0
    end
  end

  test "le menu vide affiche un état vide clair au lieu d'une carte sans plats" do
    MenuItem.update_all(available: false)

    get "/r/bipcarte/t/table-12-abc123"

    assert_response :success
    assert_select ".menu-empty", text: /La carte n'est pas encore disponible/
    assert_select "nav.menu-categories", count: 0
  end

  test "le bottom sheet expose compteur de sélection, erreur reliée et libellés accessibles" do
    get "/r/bipcarte/t/table-12-abc123"

    assert_response :success
    assert_select "#item-#{@kebab.id} .option-group[data-group-id=?]", @taille.id do
      assert_select ".option-group-count[aria-live='polite']", "0/1"
      assert_select "input[aria-describedby=?]", "sheet-error-#{@kebab.id}", count: 2
    end
    assert_select "#sheet-error-#{@kebab.id}[role='alert']", count: 1
  end

  test "le tiroir panier annonce le compteur, l'état vide et la mention à régler au comptoir" do
    get "/r/bipcarte/t/table-12-abc123"

    assert_response :success
    assert_select ".cart-toggle[aria-haspopup='dialog']" do
      assert_select "[data-cart-target='count'][aria-live='polite'][aria-atomic='true']", "0"
    end
    assert_select "#cart-drawer .cart-empty" do
      assert_select "p", /Votre panier est vide/
      assert_select "button[data-action='cart#closeDrawer']", text: "Parcourir la carte"
    end
    assert_select "#cart-drawer .cart-payment-note", "À régler au comptoir"
  end

  test "la carte expose les états de chargement et d'erreur réseau" do
    get "/r/bipcarte/t/table-12-abc123"

    assert_response :success
    assert_select "[data-menu-status-target='loading'][hidden] .bip-skeleton-stack[role='status']", count: 1
    assert_select "[data-menu-status-target='networkError'][hidden]" do
      assert_select ".bip-banner--error", text: /n'a pas pu être chargée/
      assert_select "button[data-action='menu-status#retry']", text: "Réessayer"
    end
  end

  test "la page carte préserve la bannière F26 d'ajout à une commande et les commandes en cours" do
    order = @restaurant.orders.create!(table: @table)

    get "/r/bipcarte/t/table-12-abc123?order_id=#{order.id}"

    assert_response :success
    assert_select ".add-mode-banner", text: /#{order.ticket_label}/
    assert_select ".active-orders", text: /Vos commandes en cours/
  end

  test "404 propre pour un slug inconnu" do
    get "/r/inconnu/t/table-12-abc123"

    assert_response :not_found
    assert_select "h1", "Table introuvable"
    assert_select "title", /Table introuvable/
  end

  test "la page 404 table est brandée avec des actions utiles (pas de lien mort)" do
    get "/r/inconnu/t/table-12-abc123"

    assert_response :not_found
    assert_select "main.not-found" do
      assert_select "img[alt='Bipcarte']", count: 1
      assert_select ".not-found-code", "QR code inactif"
      assert_select "button[data-action='rescan#again']", text: "Scanner à nouveau"
      assert_select "a[href='/']", text: "Retour à l'accueil"
      assert_select "[data-rescan-target='hint'][hidden]", count: 1
    end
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
    prete.transition_to!("preparing", actor: "staff")
    prete.transition_to!("ready", actor: "staff")
    servie = @restaurant.orders.create!(table: @table)
    servie.transition_to!("preparing", actor: "staff")
    servie.transition_to!("ready", actor: "staff")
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
    servie = @restaurant.orders.create!(table: @table)
    servie.transition_to!("preparing", actor: "staff")
    servie.transition_to!("ready", actor: "staff")
    servie.transition_to!("served", actor: "staff")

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

  test "la carte rend les groupes d'options de chaque plat (noms, obligatoire, min/max, deltas formatés)" do
    get "/r/bipcarte/t/table-12-abc123"

    assert_response :success
    assert_select "#item-#{@kebab.id} .option-group", count: 2

    assert_select "#item-#{@kebab.id} .option-group[data-group-id=?]", @taille.id do
      assert_select ".option-group-name", "Taille"
      assert_select ".option-group-required", "Obligatoire"
      assert_select ".option-group-constraint", "1 choix"
      assert_select "input[type='radio']", count: 2
      assert_select ".option", count: 2
      assert_select ".option-delta", text: "0,00 €"
      assert_select ".option-delta", text: "+2,50 €"
    end

    assert_select "#item-#{@kebab.id} .option-group[data-group-id=?]", @supplements.id do
      assert_select ".option-group-name", "Suppléments"
      assert_select ".option-group-required", count: 0
      assert_select ".option-group-constraint", "Jusqu'à 2 choix"
      assert_select "input[type='checkbox'][data-max='2']", count: 1
      assert_select ".option-delta", text: "+0,80 €"
    end

    # Un plat sans options n'affiche aucun groupe d'options.
    assert_select "#item-#{@eau.id} .option-group", count: 0
  end

  test "chaque plat a un champ note limité à 140 caractères avec compteur" do
    get "/r/bipcarte/t/table-12-abc123"

    assert_response :success
    assert_select "#item-#{@kebab.id} textarea[name='note'][maxlength='140']", count: 1
    assert_select "#item-#{@kebab.id} .note-counter", "0/140"
    assert_select "textarea[name='note'][maxlength='140']", count: @restaurant.menu_items.available.count
  end

  test "le panier local est rendu vide avec un total initial à 0,00 € et un bouton Commander désactivé" do
    get "/r/bipcarte/t/table-12-abc123"

    assert_response :success
    assert_select ".cart-toggle", text: /Panier \(0\)/
    assert_select ".cart-total-value", "0,00 €"
    assert_select "#cart-drawer"
    # Le bouton « Commander » (T-08 / F06) est désactivé tant que le panier est vide ;
    # l'envoi se fait en fetch JSON (aucun formulaire POST en dur dans la carte).
    assert_select "button.cart-submit[data-cart-target='submit'][disabled]", text: "Commander"
    assert_select "form[method='post']", count: 0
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

  # F28 : endpoint de polling ≤ 5 s de la disponibilité des plats (retrait à chaud).
  test "GET menu_availability renvoie les plats disponibles en JSON, sans cache" do
    get "/r/bipcarte/t/table-12-abc123/menu_availability"

    assert_response :success
    assert_equal "application/json", response.media_type
    ids = response.parsed_body["menu_item_ids"]
    assert_includes ids, @kebab.id
    assert_includes ids, @kebab_xxl.id
    assert_includes ids, @eau.id
    assert_not_includes ids, @epuise.id
    assert_match(/no-store/, response.headers["Cache-Control"].to_s)
  end

  test "GET menu_availability reflète immédiatement une bascule épuisé / remise en vente" do
    @kebab.update!(available: false)
    get "/r/bipcarte/t/table-12-abc123/menu_availability"
    assert_not_includes response.parsed_body["menu_item_ids"], @kebab.id

    @epuise.update!(available: true)
    get "/r/bipcarte/t/table-12-abc123/menu_availability"
    ids = response.parsed_body["menu_item_ids"]
    assert_includes ids, @epuise.id
    assert_not_includes ids, @kebab.id

    # La carte HTML reflète aussi la bascule au rechargement.
    get "/r/bipcarte/t/table-12-abc123"
    assert_select "#item-#{@epuise.id} .item-name", text: "Kebab épuisé"
    assert_select "#item-#{@kebab.id}", count: 0
  end

  test "GET menu_availability : table inconnue, inactive ou slug inconnu ⇒ 404" do
    get "/r/inconnu/t/table-12-abc123/menu_availability"
    assert_response :not_found

    get "/r/bipcarte/t/token-inconnu/menu_availability"
    assert_response :not_found

    @table.update!(active: false)
    get "/r/bipcarte/t/table-12-abc123/menu_availability"
    assert_response :not_found
  end

  test "la carte expose le contrôleur de disponibilité (URL, intervalle ≤ 5 s) et les identifiants de plats" do
    get "/r/bipcarte/t/table-12-abc123"

    assert_response :success
    assert_select "main.customer-menu[data-controller~='menu-availability']"
    assert_select "main.customer-menu[data-menu-availability-url-value=?]",
                  "/r/bipcarte/t/table-12-abc123/menu_availability"
    intervalle = css_select("main.customer-menu").first["data-menu-availability-interval-value"].to_i
    assert_operator intervalle, :>, 0
    assert_operator intervalle, :<=, 5000
    assert_select "article.menu-item[id=?][data-menu-item-id=?]", "item-#{@kebab.id}", @kebab.id.to_s
    assert_select "article.menu-item[id=?][data-menu-item-id=?]", "item-#{@eau.id}", @eau.id.to_s
    assert_select "[data-menu-availability-target='notice'][role='status']"
  end
end
