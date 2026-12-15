require "test_helper"

class OrderRoundCreationTest < ActionDispatch::IntegrationTest
  setup do
    @restaurant = Restaurant.create!(name: "Kebab du Coin", slug: "bipcarte")
    @table = @restaurant.tables.create!(label: "Table 7", token: "token-table-7", active: true)
    @other_table = @restaurant.tables.create!(label: "Table 8", token: "token-table-8", active: true)
    @category = @restaurant.categories.create!(name: "Kebabs", position: 0)
    @kebab = @restaurant.menu_items.create!(category: @category, name: "Kebab classique", price_cents: 850,
      station: "cuisine", available: true)
    @taille = @kebab.option_groups.create!(name: "Taille", required: true, min_sel: 1, max_sel: 1, position: 0)
    @normal = @taille.options.create!(name: "Normal", price_delta_cents: 0)
    @xxl = @taille.options.create!(name: "XXL", price_delta_cents: 250, position: 1)
    @eau = @restaurant.menu_items.create!(category: @category, name: "Eau minérale", price_cents: 200,
      station: "bar", available: true)

    @autre_restaurant = Restaurant.create!(name: "Autre", slug: "autre-resto")
    @autre_table = @autre_restaurant.tables.create!(label: "Table 1", token: "token-autre-table")
    @autre_categorie = @autre_restaurant.categories.create!(name: "Plats")
    @autre_plat = @autre_restaurant.menu_items.create!(category: @autre_categorie, name: "Sandwich", price_cents: 500)
  end

  def create_order(table: @table, restaurant: @restaurant)
    order = restaurant.orders.create!(table: table)
    round = order.order_rounds.create!
    round.order_items.create!(menu_item: @kebab, name_snapshot: "Kebab classique", unit_price_cents: 850,
      qty: 1, station: "cuisine")
    order
  end

  def valid_items
    [ { menu_item_id: @kebab.id, qty: 2, option_ids: [ @xxl.id ], note: "Sans oignons" } ]
  end

  def post_round(order:, slug: "bipcarte", token: "token-table-7", items: valid_items, key: nil)
    headers = {}
    headers["Idempotency-Key"] = key if key
    post "/r/#{slug}/t/#{token}/o/#{order.id}/rounds", params: { items: items }, headers: headers, as: :json
  end

  test "POST valide crée le tour 2 sur la même commande et renvoie 201" do
    order = create_order
    travel 6.seconds do
      assert_no_difference -> { Order.count } do
        assert_difference -> { OrderRound.count } => 1 do
          post_round(order: order)
        end
      end

      assert_response :created
      body = response.parsed_body
      assert_equal order.id, body["order_id"]
      assert_equal 1, body["ticket_number"]
      assert_equal "#001", body["ticket_label"]
      assert_equal 2, body["round_number"]
      assert_equal "Tour 2", body["round_label"]
      assert_equal "/r/bipcarte/o/#{order.id}", body["redirect_url"]
    end

    order.reload
    assert_equal 1, order.ticket_number
    assert_equal [ 1, 2 ], order.order_rounds.order(:round_number).pluck(:round_number)
    item = order.order_rounds.find_by!(round_number: 2).order_items.sole
    assert_equal 1100, item.unit_price_cents
    assert_equal 2, item.qty
    assert_equal "Sans oignons", item.note
  end

  test "double-tap : deux POST avec la même Idempotency-Key créent un seul tour et renvoient la même réponse" do
    order = create_order
    travel 6.seconds do
      assert_difference -> { OrderRound.count } => 1 do
        post_round(order: order, key: "idem-tour")
      end
      assert_response :created
      first_body = response.parsed_body

      assert_no_difference -> { OrderRound.count } do
        post_round(order: order, key: "idem-tour")
      end
      assert_response :created
      assert_equal first_body, response.parsed_body
    end
  end

  test "rate-limit : un second ajout à moins de 5 s sur la même table répond 429" do
    order = create_order
    travel 6.seconds do
      post_round(order: order, key: "tour-a")
      assert_response :created

      assert_no_difference -> { OrderRound.count } do
        post_round(order: order, items: [ { menu_item_id: @eau.id, qty: 1 } ], key: "tour-b")
      end
      assert_response :too_many_requests
      assert_match(/patienter/, response.parsed_body["error"])
    end
  end

  test "ajout immédiat après la création de la commande : 429 (quota partagé par table)" do
    order = create_order
    assert_no_difference -> { OrderRound.count } do
      post_round(order: order)
    end
    assert_response :too_many_requests
  end

  test "panier invalide ⇒ 422 sans création de tour" do
    order = create_order
    travel 6.seconds do
      assert_no_difference -> { OrderRound.count } do
        post_round(order: order, items: [])
      end
      assert_response :unprocessable_entity

      assert_no_difference -> { OrderRound.count } do
        post_round(order: order, items: [ { menu_item_id: @eau.id, qty: 0 } ])
      end
      assert_response :unprocessable_entity

      assert_no_difference -> { OrderRound.count } do
        post_round(order: order, items: [ { menu_item_id: @kebab.id, qty: 1, option_ids: [] } ])
      end
      assert_response :unprocessable_entity
    end
  end

  test "commande servie ⇒ 422 sans création de tour" do
    order = create_order
    order.transition_to!("preparing", actor: "staff")
    order.transition_to!("ready", actor: "staff")
    order.transition_to!("served", actor: "staff")
    travel 6.seconds do
      assert_no_difference -> { OrderRound.count } do
        post_round(order: order)
      end
      assert_response :unprocessable_entity
    end
  end

  test "commande d'un autre restaurant ⇒ 404" do
    autre_order = create_order(table: @autre_table, restaurant: @autre_restaurant)
    assert_no_difference -> { OrderRound.count } do
      post_round(order: autre_order, token: "token-table-7",
        items: [ { menu_item_id: @eau.id, qty: 1 } ])
    end
    assert_response :not_found
    assert_equal 1, autre_order.order_rounds.count
  end

  test "token de table inconnu ⇒ 404 sans création de tour" do
    order = create_order
    assert_no_difference -> { OrderRound.count } do
      post_round(order: order, token: "token-inconnu")
    end
    assert_response :not_found
  end

  test "token d'une autre table du même restaurant ⇒ 404 sans création de tour" do
    order = create_order
    assert_no_difference -> { OrderRound.count } do
      post_round(order: order, token: @other_table.token)
    end
    assert_response :not_found
  end

  test "l'ancienne route sans token de table n'existe plus (404)" do
    order = create_order
    assert_no_difference -> { OrderRound.count } do
      post "/r/bipcarte/o/#{order.id}/rounds", params: { items: valid_items }, as: :json
    end
    assert_response :not_found
    assert_equal 1, order.order_rounds.count
  end

  test "la carte en mode ajout expose la commande cible et un bouton « Ajouter au tour »" do
    order = create_order
    travel 6.seconds do
      get "/r/bipcarte/t/token-table-7", params: { order_id: order.id }

      assert_response :success
      assert_select "main[data-cart-order-id=?]", order.id.to_s
      assert_select ".add-mode-banner", text: /#{order.ticket_label}/
      assert_select "button.cart-submit", text: "Ajouter au tour"
    end
  end

  test "la carte ignore une commande cible d'une autre table ou servie" do
    autre_table_order = create_order(table: @other_table)
    get "/r/bipcarte/t/token-table-7", params: { order_id: autre_table_order.id }
    assert_response :success
    assert_select "main[data-cart-order-id]", count: 0
    assert_select "button.cart-submit", text: "Commander"

    servie = create_order
    servie.transition_to!("preparing", actor: "staff")
    servie.transition_to!("ready", actor: "staff")
    servie.transition_to!("served", actor: "staff")
    get "/r/bipcarte/t/token-table-7", params: { order_id: servie.id }
    assert_response :success
    assert_select "main[data-cart-order-id]", count: 0
  end

  test "le re-scan du QR liste les commandes actives avec lien de suivi sans en créer de nouvelle" do
    active = create_order
    servie = create_order
    servie.transition_to!("preparing", actor: "staff")
    servie.transition_to!("ready", actor: "staff")
    servie.transition_to!("served", actor: "staff")

    assert_no_difference -> { Order.count } do
      get "/r/bipcarte/t/token-table-7"
    end

    assert_response :success
    assert_select ".active-orders a[href=?]", "/r/bipcarte/o/#{active.id}", text: active.ticket_label
    assert_select ".active-orders a", text: servie.ticket_label, count: 0
  end
end
