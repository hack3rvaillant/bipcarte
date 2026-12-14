require "test_helper"

# F26 — écran /staff : prise de commande par le personnel connecté (session /admin/login),
# pipeline partagé avec la commande QR, idempotence double-tap, rate-limit staff adapté.
class StaffOrdersTest < ActionDispatch::IntegrationTest
  setup do
    @restaurant = restaurants(:bipcarte)
    @table = @restaurant.tables.create!(label: "Table 7", token: "staff-token-7", active: true)
    @inactive_table = @restaurant.tables.create!(label: "Table 9", token: "staff-token-9", active: false)
    @category = @restaurant.categories.create!(name: "Kebabs", position: 0)

    @kebab = @restaurant.menu_items.create!(category: @category, name: "Kebab classique", price_cents: 850,
      station: "cuisine", position: 0, available: true)
    @taille = @kebab.option_groups.create!(name: "Taille", required: true, min_sel: 1, max_sel: 1, position: 0)
    @normal = @taille.options.create!(name: "Normal", price_delta_cents: 0, position: 0)
    @xxl = @taille.options.create!(name: "XXL", price_delta_cents: 250, position: 1)
    @supplements = @kebab.option_groups.create!(name: "Suppléments", required: false, min_sel: 0, max_sel: 2, position: 1)
    @cheddar = @supplements.options.create!(name: "Cheddar", price_delta_cents: 80, position: 0)
    @eau = @restaurant.menu_items.create!(category: @category, name: "Eau minérale", price_cents: 200,
      station: "bar", position: 1, available: true)
    @epuise = @restaurant.menu_items.create!(category: @category, name: "Kebab épuisé", price_cents: 900,
      station: "cuisine", position: 2, available: false)

    @autre = Restaurant.create!(name: "Autre", slug: "staff-autre")
    @autre_table = @autre.tables.create!(label: "Table 1", token: "staff-token-autre", active: true)
    @autre_categorie = @autre.categories.create!(name: "Plats")
    @autre_plat = @autre.menu_items.create!(category: @autre_categorie, name: "Sandwich", price_cents: 500)
  end

  def add_to_cart(menu_item: @kebab, qty: 1, options: nil, note: "Sans oignons")
    options ||= menu_item == @kebab ? { @taille.id => @xxl.id } : {}
    post "/staff/cart_items", params: { line: { menu_item_id: menu_item.id, qty: qty, note: note, options: options } }
  end

  def post_staff_order(table_id: @table.id, key: "cle-staff-1")
    post "/staff/orders", params: { table_id: table_id, idempotency_key: key }
  end

  # --- Autorisation (même session que /kitchen) ---

  test "sans session, /staff et POST /staff/orders redirigent vers /admin/login sans écriture" do
    get "/staff"
    assert_redirected_to "/admin/login"

    assert_no_difference("Order.count") do
      post_staff_order
    end
    assert_redirected_to "/admin/login"

    get "/staff/orders/1/confirmation"
    assert_redirected_to "/admin/login"
  end

  test "après déconnexion, /staff redirige vers le login" do
    sign_in_as
    get "/staff"
    assert_response :success

    delete "/admin/logout"
    get "/staff"
    assert_redirected_to "/admin/login"
  end

  # --- Écran de saisie ---

  test "GET /staff liste les tables actives et les plats disponibles avec options, note et quantité" do
    sign_in_as

    get "/staff"

    assert_response :success
    assert_select "h1", "Prise de commande"
    assert_select "select[name='table_id'] option", text: "Table 7"
    assert_select "select[name='table_id'] option", text: "Table 9", count: 0
    assert_select "input[name='idempotency_key']"
    assert_select "#staff-item-#{@kebab.id}"
    assert_select "#staff-item-#{@eau.id}"
    assert_select "#staff-item-#{@epuise.id}", count: 0
    assert_select "#staff-item-#{@kebab.id} input[type='radio'][name='line[options][#{@taille.id}]']", count: 2
    assert_select "#staff-item-#{@kebab.id} input[type='checkbox'][name='line[options][#{@supplements.id}][]']"
    assert_select "#staff-item-#{@kebab.id} textarea[name='line[note]'][maxlength='140']"
    assert_select "#staff-item-#{@kebab.id} input[name='line[qty]']"
    assert_select ".staff-cart-empty", text: /Panier vide/
  end

  test "ajout au panier : récapitulatif, total recalculé serveur et quantités ± puis retrait" do
    sign_in_as

    add_to_cart(qty: 1)
    assert_redirected_to "/staff"
    follow_redirect!
    assert_select ".staff-cart-line", count: 1
    assert_select ".staff-cart-line", text: /Kebab classique/
    assert_select ".staff-cart-line", text: /XXL/
    assert_select ".staff-cart-total", text: /11,00 €/

    patch "/staff/cart_items/0/increment"
    assert_redirected_to "/staff"
    follow_redirect!
    assert_select ".staff-cart-total", text: /22,00 €/

    patch "/staff/cart_items/0/decrement"
    assert_redirected_to "/staff"
    follow_redirect!
    assert_select ".staff-cart-total", text: /11,00 €/

    delete "/staff/cart_items/0"
    assert_redirected_to "/staff"
    follow_redirect!
    assert_select ".staff-cart-empty", text: /Panier vide/
  end

  test "ajout au panier refusé si groupe obligatoire manquant ou option inconnue" do
    sign_in_as

    post "/staff/cart_items", params: { line: { menu_item_id: @kebab.id, qty: 1, options: {} } }
    assert_redirected_to "/staff"
    follow_redirect!
    assert_select ".staff-alert", text: /Taille.*1 choix minimum/
    assert_select ".staff-cart-empty", text: /Panier vide/

    post "/staff/cart_items", params: { line: { menu_item_id: @kebab.id, qty: 1, options: { @taille.id => 999_999 } } }
    assert_redirected_to "/staff"
    follow_redirect!
    assert_select ".staff-alert", text: /option inconnue/i
    assert_select ".staff-cart-empty", text: /Panier vide/
  end

  # --- Envoi de la commande ---

  test "POST valide crée une commande staff (statut received) et redirige vers la confirmation numérotée" do
    sign_in_as
    add_to_cart(qty: 2, options: { @taille.id => @xxl.id, @supplements.id => [ @cheddar.id ] })

    assert_difference("Order.count", 1) do
      post_staff_order
    end

    order = Order.last
    assert_redirected_to "/staff/orders/#{order.id}/confirmation"
    assert_equal "received", order.status
    assert_equal 1, order.ticket_number
    assert_equal @restaurant, order.restaurant
    assert_equal @table, order.table
    assert_equal 1, order.order_rounds.first.round_number

    item = order.order_rounds.first.order_items.first
    assert_equal "Kebab classique", item.name_snapshot
    assert_equal 1180, item.unit_price_cents
    assert_equal 2, item.qty
    assert_equal "Sans oignons", item.note
    assert_equal "cuisine", item.station
    assert_equal 2, item.options_snapshot.size

    event = order.order_events.first
    assert_nil event.from_status
    assert_equal "received", event.to_status
    assert_equal "staff", event.actor

    follow_redirect!
    assert_response :success
    assert_select ".staff-confirmation-ticket-number", "#001"
    assert_select ".staff-confirmation-table", "Table 7"
    assert_select ".confirmation-payment-note", /à régler au comptoir/
    assert_select "input", count: 0
    assert_select "form", count: 0
  end

  test "même clé d'idempotence deux fois ⇒ une seule commande et même redirection" do
    sign_in_as
    add_to_cart

    assert_difference("Order.count", 1) do
      post_staff_order(key: "double-tap-staff")
      @first_location = response.location
      assert_response :redirect

      post_staff_order(key: "double-tap-staff")
      assert_response :redirect
      assert_equal @first_location, response.location
    end
    assert_equal 1, Order.count
  end

  test "deux commandes staff successives sur la même table à moins de 5 s sont toutes acceptées" do
    sign_in_as

    add_to_cart
    post_staff_order(key: "staff-rapide-1")
    assert_response :redirect
    first_location = response.location

    add_to_cart
    post_staff_order(key: "staff-rapide-2")
    assert_response :redirect
    assert_not_equal first_location, response.location

    assert_equal 2, Order.count
    assert_equal [ 1, 2 ], Order.order(:ticket_number).pluck(:ticket_number)
  end

  test "rafale au-delà du seuil staff ⇒ 429 sans création" do
    PlaceOrder::STAFF_RATE_LIMIT_MAX.times do
      order = @restaurant.orders.create!(table: @table, status: "received")
      order.order_events.create!(from_status: nil, to_status: "received", actor: "staff")
    end

    sign_in_as
    add_to_cart

    assert_no_difference("Order.count") do
      post_staff_order(key: "rafale-staff")
    end
    assert_response :too_many_requests
    assert_select ".staff-alert", text: /patienter/
  end

  test "POST avec une table d'un autre restaurant ⇒ 404 sans création" do
    sign_in_as
    add_to_cart

    assert_no_difference("Order.count") do
      post_staff_order(table_id: @autre_table.id)
    end
    assert_response :not_found
  end

  test "POST avec une table inactive ⇒ 404 sans création" do
    sign_in_as
    add_to_cart

    assert_no_difference("Order.count") do
      post_staff_order(table_id: @inactive_table.id)
    end
    assert_response :not_found
  end

  test "POST avec un plat épuisé entre l'ajout et l'envoi ⇒ 422 sans création, panier conservé" do
    sign_in_as
    add_to_cart
    @kebab.update!(available: false)

    assert_no_difference("Order.count") do
      post_staff_order
    end
    assert_response :unprocessable_entity
    assert_select ".staff-alert", text: /disponible/
    assert_select ".staff-cart-line", text: /Kebab classique/
  end

  test "POST avec panier vide ⇒ 422 sans création" do
    sign_in_as

    assert_no_difference("Order.count") do
      post_staff_order
    end
    assert_response :unprocessable_entity
    assert_select ".staff-alert", text: /panier est vide/i
  end

  test "POST avec une clé d'idempotence trop longue ⇒ 422 sans création" do
    sign_in_as
    add_to_cart

    assert_no_difference("Order.count") do
      post_staff_order(key: "k" * 129)
    end
    assert_response :unprocessable_entity
  end

  test "GET confirmation d'une commande d'un autre restaurant ⇒ 404" do
    autre_order = @autre.orders.create!(table: @autre_table, status: "received")
    sign_in_as

    get "/staff/orders/#{autre_order.id}/confirmation"
    assert_response :not_found
  end

  test "la commande staff partage la numérotation journalière avec les commandes QR" do
    @restaurant.orders.create!(table: @table, status: "received")
    sign_in_as
    add_to_cart

    post_staff_order
    assert_response :redirect
    assert_equal 2, Order.last.ticket_number
  end

  test "ajout au panier avec des paramètres invalides est refusé proprement (jamais 500)" do
    sign_in_as

    post "/staff/cart_items", params: {}
    assert_redirected_to "/staff"
    follow_redirect!
    assert_select ".staff-alert", text: /introuvable/i

    post "/staff/cart_items", params: { line: { menu_item_id: @eau.id, qty: "deux" } }
    assert_redirected_to "/staff"
    follow_redirect!
    assert_select ".staff-alert", text: /Quantité invalide/

    post "/staff/cart_items", params: { line: { menu_item_id: @eau.id, qty: 1, options: "junk" } }
    assert_redirected_to "/staff"
    follow_redirect!
    assert_select ".staff-alert", text: /Options invalides/

    post "/staff/cart_items", params: { line: { menu_item_id: @eau.id, qty: 1, options: { @taille.id => "abc" } } }
    assert_redirected_to "/staff"
    follow_redirect!
    assert_select ".staff-alert", text: /Options invalides/

    assert_select ".staff-cart-empty", text: /Panier vide/
  end

  test "opérations de panier avec un index invalide redirigent sans erreur" do
    sign_in_as

    patch "/staff/cart_items/abc/increment"
    assert_redirected_to "/staff"
    patch "/staff/cart_items/99/decrement"
    assert_redirected_to "/staff"
    delete "/staff/cart_items/99"
    assert_redirected_to "/staff"

    follow_redirect!
    assert_response :success
  end

  test "un compte sans restaurant rattaché obtient 404 sur /staff" do
    orphelin = User.create!(email_address: "sans-resto@example.com", password: "password123", restaurant: nil)
    sign_in_as(orphelin)

    get "/staff"
    assert_response :not_found
  end

  test "une catégorie sans plat disponible est ignorée dans l'écran de saisie" do
    @restaurant.categories.create!(name: "Vide", position: 1)
    sign_in_as

    get "/staff"
    assert_response :success
    assert_select "#staff-item-#{@kebab.id}"
  end

  # --- Retours de revue Inès (PR #23) ---

  test "ajout au-delà du plafond de lignes : redirection avec alerte, jamais 500 CookieOverflow" do
    sign_in_as

    StaffCart::MAX_LINES.times { add_to_cart(menu_item: @eau, note: "") }
    assert_redirected_to "/staff"

    add_to_cart(menu_item: @eau, note: "")
    assert_redirected_to "/staff"
    follow_redirect!
    assert_response :success
    assert_select ".staff-alert", text: /Panier plein/i
    assert_select ".staff-cart-line", count: StaffCart::MAX_LINES
  end

  test "panier plein de notes longues aléatoires reste lisible sur GET /staff (pas de dépassement de cookie)" do
    sign_in_as
    rng = Random.new(20_261_214)
    alphabet = [ "\"", "\\", "é", "€", "😀", "a", "Z", "\u0001", " ", "'" ]
    note = Array.new(140) { alphabet[rng.rand(alphabet.size)] }.join

    StaffCart::MAX_LINES.times do
      # chaque ajout est soit accepté (panier plein de taille), soit refusé proprement
      add_to_cart(menu_item: @eau, note: note)
      assert_response :redirect
    end

    cookie_headers = Array(response.headers["Set-Cookie"])
    cookie_headers.each do |header|
      assert_operator header.bytesize, :<, 4_096, "en-tête Set-Cookie trop volumineux"
    end

    get "/staff"
    assert_response :success
    assert_select ".staff-cart-line", minimum: 1
  end

  test "POST /staff/orders sans champ idempotency_key ⇒ clé de session utilisée, une seule commande" do
    sign_in_as
    add_to_cart

    assert_difference("Order.count", 1) do
      post "/staff/orders", params: { table_id: @table.id }
      assert_response :redirect

      post "/staff/orders", params: { table_id: @table.id }
      assert_response :unprocessable_entity
    end
    assert_predicate Order.last.idempotency_key, :present?
  end

  test "rejeu de la même clé d'idempotence avec un panier reconstitué ⇒ commande existante réutilisée" do
    sign_in_as
    add_to_cart
    post_staff_order(key: "rejeu-panier")
    assert_response :redirect
    first_location = response.location
    first_order = Order.last

    # Le personnel a reconstitué un panier (ou un double envoi tardif) avec la même clé.
    add_to_cart
    assert_no_difference("Order.count") do
      post_staff_order(key: "rejeu-panier")
    end
    assert_response :redirect
    assert_equal first_location, response.location
    assert_equal first_order.id, Order.last.id
    assert_equal 1, first_order.ticket_number
  end

  test "GET /staff après suppression du plat du panier : panier vide et bouton d'envoi désactivé" do
    sign_in_as
    add_to_cart(menu_item: @eau, note: "")
    @eau.destroy!

    get "/staff"
    assert_response :success
    assert_select ".staff-cart-empty", text: /Panier vide/
    assert_select "button.staff-submit[disabled]"
    assert_select ".staff-cart-line", count: 0
  end

  test "ajout au panier d'un plat d'un autre restaurant : refusé en requête" do
    sign_in_as

    add_to_cart(menu_item: @autre_plat, note: "")
    assert_redirected_to "/staff"
    follow_redirect!
    assert_select ".staff-alert", text: /introuvable/i
    assert_select ".staff-cart-empty", text: /Panier vide/
  end

  test "ajout au panier avec une note contenant un octet NUL : refusé dès l'ajout" do
    sign_in_as

    add_to_cart(menu_item: @eau, note: "sans\u0000oignons")
    assert_redirected_to "/staff"
    follow_redirect!
    assert_select ".staff-alert", text: /Note invalide/
    assert_select ".staff-cart-empty", text: /Panier vide/
  end
end
