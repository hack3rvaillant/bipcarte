require "test_helper"

class OrderCreationTest < ActionDispatch::IntegrationTest
  setup do
    @restaurant = Restaurant.create!(name: "Kebab du Coin", slug: "bipcarte")
    @table = @restaurant.tables.create!(label: "Table 7", token: "token-table-7", active: true)
    @other_table = @restaurant.tables.create!(label: "Table 8", token: "token-table-8", active: true)
    @category = @restaurant.categories.create!(name: "Kebabs", position: 0)

    @kebab = @restaurant.menu_items.create!(category: @category, name: "Kebab classique", price_cents: 850,
      station: "cuisine", position: 0, available: true)
    @taille = @kebab.option_groups.create!(name: "Taille", required: true, min_sel: 1, max_sel: 1, position: 0)
    @normal = @taille.options.create!(name: "Normal", price_delta_cents: 0, position: 0)
    @xxl = @taille.options.create!(name: "XXL", price_delta_cents: 250, position: 1)
    @supplements = @kebab.option_groups.create!(name: "Suppléments", required: false, min_sel: 0, max_sel: 2, position: 1)
    @cheddar = @supplements.options.create!(name: "Cheddar", price_delta_cents: 80, position: 0)
    @epuise = @restaurant.menu_items.create!(category: @category, name: "Kebab épuisé", price_cents: 900,
      station: "cuisine", position: 2, available: false)
    @eau = @restaurant.menu_items.create!(category: @category, name: "Eau minérale", price_cents: 200,
      station: "bar", position: 1, available: true)

    @autre_restaurant = Restaurant.create!(name: "Autre", slug: "autre-resto")
    @autre_table = @autre_restaurant.tables.create!(label: "Table 1", token: "token-autre-table", active: true)
  end

  def valid_items
    [ { menu_item_id: @kebab.id, qty: 2, option_ids: [ @xxl.id, @cheddar.id ], note: "Sans oignons" } ]
  end

  def post_order(items: valid_items, slug: "bipcarte", token: "token-table-7", key: nil)
    headers = {}
    headers["Idempotency-Key"] = key if key
    post "/r/#{slug}/t/#{token}/orders", params: { items: items }, headers: headers, as: :json
  end

  test "POST valide crée une commande et renvoie 201 avec la confirmation" do
    assert_difference("Order.count", 1) do
      post_order
    end

    assert_response :created
    body = response.parsed_body
    order = Order.last
    assert_equal order.id, body["order_id"]
    assert_equal 1, body["ticket_number"]
    assert_equal "#001", body["ticket_label"]
    assert_equal "received", body["status"]
    assert_equal "/r/bipcarte/o/#{order.id}/confirmation", body["redirect_url"]
    assert_equal "/r/bipcarte/o/#{order.id}", body["tracking_url"]

    assert_equal @table, order.table
    assert_equal "received", order.status
    assert_equal 1, order.order_rounds.first.round_number
    item = order.order_rounds.first.order_items.first
    assert_equal 1180, item.unit_price_cents
    assert_equal 2, item.qty
    assert_equal "Sans oignons", item.note
  end

  test "POST avec prix falsifié côté client : le montant serveur fait foi" do
    post_order(items: [ { menu_item_id: @kebab.id, qty: 1, option_ids: [ @normal.id ],
      price_cents: 1, unit_price_cents: 1, total_cents: 0 } ])

    assert_response :created
    item = Order.last.order_rounds.first.order_items.first
    assert_equal 850, item.unit_price_cents
  end

  test "deux POST avec la même Idempotency-Key créent une seule commande et renvoient la même réponse" do
    assert_difference("Order.count", 1) do
      post_order(key: "idem-cle-1")
      first_body = response.parsed_body
      first_status = response.status

      post_order(key: "idem-cle-1")

      assert_equal first_status, response.status
      assert_equal first_body, response.parsed_body
    end
    assert_equal 201, response.status
    assert_equal 1, Order.count
  end

  test "POST sur plat indisponible ⇒ 422 sans création" do
    assert_no_difference("Order.count") do
      post_order(items: [ { menu_item_id: @epuise.id, qty: 1 } ])
    end

    assert_response :unprocessable_entity
    assert_match(/disponible/, response.parsed_body["error"])
  end

  test "POST avec option invalide, quantité nulle ou note trop longue ⇒ 422" do
    assert_no_difference("Order.count") do
      post_order(items: [ { menu_item_id: @kebab.id, qty: 1, option_ids: [ @normal.id, 999_999 ] } ])
    end
    assert_response :unprocessable_entity

    assert_no_difference("Order.count") do
      post_order(items: [ { menu_item_id: @eau.id, qty: 0 } ])
    end
    assert_response :unprocessable_entity

    assert_no_difference("Order.count") do
      post_order(items: [ { menu_item_id: @eau.id, qty: 1, note: "a" * 141 } ])
    end
    assert_response :unprocessable_entity
  end

  test "POST avec panier vide ou payload sans items ⇒ 422" do
    assert_no_difference("Order.count") do
      post_order(items: [])
    end
    assert_response :unprocessable_entity

    assert_no_difference("Order.count") do
      post "/r/bipcarte/t/token-table-7/orders", params: {}, as: :json
    end
    assert_response :unprocessable_entity
  end

  test "POST avec un payload mal typé ⇒ 422 sans coercition ni 500" do
    payloads_invalides = [
      { description: "option_ids objet", line: { menu_item_id: @kebab.id, qty: 1, option_ids: { "a" => 1 } } },
      { description: "qty énorme", line: { menu_item_id: @eau.id, qty: 2_000_000_000_000 } },
      { description: "qty au-dessus du plafond", line: { menu_item_id: @eau.id, qty: 100 } },
      { description: "qty décimal", line: { menu_item_id: @eau.id, qty: 1.9 } },
      { description: "qty chaîne", line: { menu_item_id: @eau.id, qty: "2" } },
      { description: "qty absent", line: { menu_item_id: @eau.id } },
      { description: "option_id non numérique", line: { menu_item_id: @kebab.id, qty: 1, option_ids: [ "#{@normal.id}junk" ] } },
      { description: "option_id chaîne numérique", line: { menu_item_id: @kebab.id, qty: 1, option_ids: [ @normal.id.to_s ] } },
      { description: "menu_item_id chaîne", line: { menu_item_id: @eau.id.to_s, qty: 1 } },
      { description: "note non chaîne", line: { menu_item_id: @eau.id, qty: 1, note: 123 } }
    ]

    payloads_invalides.each do |cas|
      assert_no_difference("Order.count", "devrait refuser : #{cas[:description]}") do
        post_order(items: [ cas[:line] ])
      end
      assert_response :unprocessable_entity, "devrait répondre 422 pour : #{cas[:description]}"
    end
  end

  test "POST avec un octet NUL dans la note ⇒ 422 sans création (jamais 500)" do
    body = { items: [ { menu_item_id: @eau.id, qty: 1, note: "a\u0000b" } ] }.to_json

    assert_no_difference("Order.count") do
      post "/r/bipcarte/t/token-table-7/orders",
           params: body,
           headers: { "Content-Type" => "application/json" }
    end

    assert_response :unprocessable_entity
    assert_match(/note invalide/i, response.parsed_body["error"])
  end

  test "POST avec une ligne non-objet dans items ⇒ 422 sans création" do
    assert_no_difference("Order.count") do
      post_order(items: [ { menu_item_id: @eau.id, qty: 1 }, "junk" ])
    end

    assert_response :unprocessable_entity
    assert_match(/invalide/i, response.parsed_body["error"])
  end

  test "POST avec mauvais slug, mauvais token ou token d'un autre restaurant ⇒ 404" do
    assert_no_difference("Order.count") do
      post_order(slug: "inconnu")
    end
    assert_response :not_found

    assert_no_difference("Order.count") do
      post_order(token: "token-inconnu")
    end
    assert_response :not_found

    assert_no_difference("Order.count") do
      post_order(slug: "bipcarte", token: "token-autre-table")
    end
    assert_response :not_found
  end

  test "POST sur une table inactive ⇒ 404" do
    @table.update!(active: false)

    assert_no_difference("Order.count") do
      post_order
    end
    assert_response :not_found
  end

  test "GET confirmation : numéro en très grand, mot d'ordre et mention paiement comptoir" do
    post_order
    order = Order.last

    get "/r/bipcarte/o/#{order.id}/confirmation"

    assert_response :success
    assert_select "main.order-confirmation[data-order-id=?]", order.id.to_s
    assert_select ".confirmation-ticket-number", "#001"
    assert_select ".confirmation-tagline", "Commandez, on vous appelle."
    assert_select ".confirmation-payment-note", /à régler au comptoir/
    assert_select "meta[http-equiv='refresh'][content=?]", "5;url=/r/bipcarte/o/#{order.id}"
    assert_select "a[href=?]", "/r/bipcarte/o/#{order.id}", text: /suivi/i
  end

  test "GET suivi : numéro en en-tête, statut Reçue et mention à régler au comptoir" do
    post_order
    order = Order.last

    get "/r/bipcarte/o/#{order.id}"

    assert_response :success
    assert_select "main[data-slug=?][data-order-id=?]", "bipcarte", order.id.to_s
    assert_select "h1", "Suivi de commande"
    assert_select ".order-ticket-label", "#001"
    assert_select ".order-status", "Reçue"
    assert_select ".order-payment-note", /À régler au comptoir/
  end

  test "GET suivi et confirmation : mauvais slug ou commande d'un autre restaurant ⇒ 404" do
    post_order
    order = Order.last

    get "/r/inconnu/o/#{order.id}"
    assert_response :not_found

    get "/r/autre-resto/o/#{order.id}"
    assert_response :not_found

    get "/r/autre-resto/o/#{order.id}/confirmation"
    assert_response :not_found

    get "/r/bipcarte/o/999999"
    assert_response :not_found
  end

  test "aucune donnée personnelle demandée ni stockée" do
    post_order

    assert_response :created
    colonnes = Order.column_names + OrderItem.column_names
    %w[customer_name name phone email phone_number address].each do |colonne|
      assert_not_includes colonnes, colonne
    end

    get "/r/bipcarte/o/#{Order.last.id}"
    assert_select "input", count: 0
    assert_select "form", count: 0
  end

  # F28 : le plat était disponible quand le client l'a mis au panier, puis passe épuisé.
  # Le POST (panier falsifié ou périmé) est refusé transactionnellement.
  test "POST avec un plat devenu épuisé après l'ajout au panier ⇒ 422, aucun Order/OrderRound/OrderItem/OrderEvent" do
    @kebab.update!(available: false)

    avant = [ Order.count, OrderRound.count, OrderItem.count, OrderEvent.count ]
    post_order
    assert_equal avant, [ Order.count, OrderRound.count, OrderItem.count, OrderEvent.count ]

    assert_response :unprocessable_entity
    assert_match(/Kebab classique.*plus disponible/, response.parsed_body["error"])
  end

  test "POST panier mixte (un plat valide + un plat épuisé) ⇒ 422 et aucune ligne créée" do
    @kebab.update!(available: false)

    avant = [ Order.count, OrderRound.count, OrderItem.count, OrderEvent.count ]
    post_order(items: [
      { menu_item_id: @eau.id, qty: 1 },
      { menu_item_id: @kebab.id, qty: 1, option_ids: [ @normal.id ] }
    ])
    assert_equal avant, [ Order.count, OrderRound.count, OrderItem.count, OrderEvent.count ]

    assert_response :unprocessable_entity
    assert_match(/plus disponible/, response.parsed_body["error"])
  end

  test "commande déjà passée : reste lisible et ses snapshots sont intacts après passage épuisé du plat" do
    post_order
    order = Order.last
    item = order.order_rounds.first.order_items.first
    avant = item.attributes.slice("name_snapshot", "unit_price_cents", "qty", "note", "station", "options_snapshot")

    @kebab.update!(available: false)

    get "/r/bipcarte/o/#{order.id}"
    assert_response :success
    assert_select ".order-ticket-label", "#001"

    get "/r/bipcarte/o/#{order.id}/confirmation"
    assert_response :success
    assert_select ".confirmation-ticket-number", "#001"

    # Le plat épuisé n'est plus sur la carte, mais la commande passée garde ses lignes.
    get "/r/bipcarte/t/token-table-7"
    assert_select "#item-#{@kebab.id}", count: 0

    item.reload
    assert_equal avant, item.attributes.slice("name_snapshot", "unit_price_cents", "qty", "note", "station", "options_snapshot")
    assert_equal 1, order.reload.order_rounds.first.order_items.count
  end
end
