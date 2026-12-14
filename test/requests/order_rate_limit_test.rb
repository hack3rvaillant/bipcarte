require "test_helper"

# Backpressure F06/F07 (QUALITE.md §3.5) : 1 commande / 5 s / table + idempotence double-tap.
class OrderRateLimitTest < ActionDispatch::IntegrationTest
  setup do
    @restaurant = Restaurant.create!(name: "Kebab du Coin", slug: "bipcarte")
    @table = @restaurant.tables.create!(label: "Table 7", token: "token-table-7", active: true)
    @other_table = @restaurant.tables.create!(label: "Table 8", token: "token-table-8", active: true)
    @category = @restaurant.categories.create!(name: "Kebabs", position: 0)
    @eau = @restaurant.menu_items.create!(category: @category, name: "Eau minérale", price_cents: 200,
      station: "bar", available: true)
  end

  def post_order(token: "token-table-7", key: nil, items: [ { menu_item_id: @eau.id, qty: 1 } ])
    headers = {}
    headers["Idempotency-Key"] = key if key
    post "/r/bipcarte/t/#{token}/orders", params: { items: items }, headers: headers, as: :json
  end

  test "deux POST sans clé à moins de 5 s sur la même table : le second est refusé en 429" do
    assert_difference("Order.count", 1) do
      post_order
      assert_response :created

      post_order

      assert_response :too_many_requests
      assert_match(/patienter/, response.parsed_body["error"])
    end
    assert_equal 1, Order.count
  end

  test "deux POST avec des clés différentes à moins de 5 s : le second est refusé en 429" do
    assert_difference("Order.count", 1) do
      post_order(key: "cle-a")
      assert_response :created

      post_order(key: "cle-b")

      assert_response :too_many_requests
    end
  end

  test "deux POST avec la même Idempotency-Key à moins de 5 s : une seule commande, même réponse, pas de 429" do
    assert_difference("Order.count", 1) do
      post_order(key: "cle-double-tap")
      first_body = response.parsed_body
      assert_response :created

      post_order(key: "cle-double-tap")

      assert_response :created
      assert_equal first_body, response.parsed_body
    end
  end

  test "une commande sur une autre table à moins de 5 s est autorisée" do
    assert_difference("Order.count", 2) do
      post_order(token: "token-table-7")
      assert_response :created

      post_order(token: "token-table-8")
      assert_response :created
    end
  end

  test "la même table peut recommander après 5 s" do
    assert_difference("Order.count", 2) do
      post_order
      assert_response :created

      travel 6.seconds do
        post_order
        assert_response :created
      end
    end
  end

  test "un panier refusé (422) ne consomme pas le quota de rate-limit" do
    assert_no_difference("Order.count") do
      post_order(items: [ { menu_item_id: @eau.id, qty: 0 } ])
      assert_response :unprocessable_entity
    end

    assert_difference("Order.count", 1) do
      post_order
      assert_response :created
    end
  end

  test "un panier invalide dans la fenêtre de rate-limit reçoit 422 (pas 429)" do
    post_order
    assert_response :created

    post_order(items: [ { menu_item_id: @eau.id, qty: 0 } ])

    assert_response :unprocessable_entity
  end

  test "le 429 ne crée aucune commande ni événement" do
    post_order
    assert_response :created

    assert_no_difference([ "Order.count", "OrderEvent.count" ]) do
      post_order(key: "nouvelle-cle")
    end
    assert_response :too_many_requests
  end
end
