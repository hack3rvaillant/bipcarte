require "test_helper"

# Backpressure T5 — anti-flood panier invalide (20 POST / 60 s / table) et
# Retry-After des 429 de commande (matrice spec rate limiting §5 points 1, 2, 3, 4, 7).
class CustomerOrderAntiFloodTest < ActionDispatch::IntegrationTest
  POLICY = RateLimit::Policies.fetch(:customer_order_anti_flood)

  setup do
    @restaurant = Restaurant.create!(name: "Anti-flood Resto", slug: "anti-flood-resto")
    @table = @restaurant.tables.create!(label: "Table 1", token: "anti-flood-token-1", active: true)
    @other_table = @restaurant.tables.create!(label: "Table 2", token: "anti-flood-token-2", active: true)
    @category = @restaurant.categories.create!(name: "Boissons", position: 0)
    @eau = @restaurant.menu_items.create!(category: @category, name: "Eau minérale", price_cents: 200,
      station: "bar", available: true)
  end

  def post_order(token: "anti-flood-token-1", key: nil, items: [ { menu_item_id: @eau.id, qty: 1 } ])
    headers = {}
    headers["Idempotency-Key"] = key if key
    post "/r/anti-flood-resto/t/#{token}/orders", params: { items: items }, headers: headers, as: :json
  end

  def invalid_items
    [ { menu_item_id: @eau.id, qty: 0 } ]
  end

  test "point 1 : 20 paniers invalides répondent 422, le 21e POST répond 429 JSON + Retry-After, aucune commande créée" do
    assert_no_difference([ "Order.count", "OrderEvent.count" ]) do
      POLICY.to.times do
        post_order(items: invalid_items)
        assert_response :unprocessable_entity
      end

      logs = capture_rate_limit_logs { post_order(items: invalid_items) }

      assert_response :too_many_requests
      seconds = assert_retry_after_header(within: POLICY.within)
      body = response.parsed_body
      assert_equal seconds, body["retry_after"]
      assert body["error"].present?

      rejected = logs.find { |entry| entry["event"] == "rate_limit.rejected" }
      assert rejected, "log rate_limit.rejected attendu"
      assert_equal "customer_order_anti_flood", rejected["policy"]
      assert_equal 20, rejected["to"]
      assert_equal 60, rejected["within"]
      assert_match(/\A[0-9a-f]{16}\z/, rejected["key_hash"])
      assert_not_includes logs.to_json, "anti-flood-token-1"
    end
  end

  test "point 1 : la clé d'idempotence trop longue (422) compte aussi dans le compteur de flood" do
    long_key = "k" * 129

    (POLICY.to - 1).times do
      post_order(items: invalid_items)
      assert_response :unprocessable_entity
    end
    post_order(key: long_key)
    assert_response :unprocessable_entity

    post_order(items: invalid_items)
    assert_response :too_many_requests
  end

  test "point 1 : le 21e POST est refusé même avec un panier valide (toutes réponses confondues)" do
    POLICY.to.times do
      post_order(items: invalid_items)
      assert_response :unprocessable_entity
    end

    assert_no_difference("Order.count") do
      post_order
    end
    assert_response :too_many_requests
  end

  test "point 3 : isolation par table — une table saturée ne bloque pas l'autre" do
    POLICY.to.times { post_order(items: invalid_items) }
    post_order(items: invalid_items)
    assert_response :too_many_requests

    assert_difference("Order.count", 1) do
      post_order(token: "anti-flood-token-2")
    end
    assert_response :created
  end

  test "point 3 : la fenêtre expire après 60 s et le compteur repart" do
    POLICY.to.times { post_order(items: invalid_items) }
    post_order(items: invalid_items)
    assert_response :too_many_requests

    travel (POLICY.within + 1).seconds do
      post_order(items: invalid_items)
      assert_response :unprocessable_entity
    end
  end

  test "point 4 : panne du store (increment nil) ⇒ fail_open, la requête est traitée et la panne journalisée" do
    logs = capture_rate_limit_logs do
      with_unavailable_cache_store do
        post_order(items: invalid_items)
        assert_response :unprocessable_entity
      end
    end

    entry = logs.find { |log| log["event"] == "rate_limit.store_unavailable" }
    assert entry, "log rate_limit.store_unavailable attendu"
    assert_equal "customer_order_anti_flood", entry["policy"]
    assert_equal "fail_open", entry["decision"]

    with_unavailable_cache_store do
      assert_difference("Order.count", 1) do
        post_order(key: "panne-store")
      end
    end
    assert_response :created
  end

  test "point 7 : rejeu idempotent reste 201 sans consommer le quota de commande" do
    assert_difference("Order.count", 1) do
      post_order(key: "rejeu-anti-flood")
      first_body = response.parsed_body
      assert_response :created

      post_order(key: "rejeu-anti-flood")
      assert_response :created
      assert_equal first_body, response.parsed_body
    end
  end

  test "point 7 : 422-avant-429 conservé dans la fenêtre de 5 s après une commande valide" do
    assert_difference("Order.count", 1) do
      post_order
      assert_response :created

      post_order(items: invalid_items)
      assert_response :unprocessable_entity
    end
  end

  test "point 2 : Retry-After présent et cohérent sur les 429 de commande client et staff" do
    post_order
    assert_response :created
    post_order(key: "quota-client")
    assert_response :too_many_requests
    assert_retry_after_header(within: RateLimit::Policies.fetch(:customer_order).within)

    staff_restaurant = restaurants(:bipcarte)
    staff_table = staff_restaurant.tables.create!(label: "Table staff", token: "anti-flood-staff", active: true)
    staff_item = staff_restaurant.menu_items.create!(category: staff_restaurant.categories.create!(name: "Bar", position: 0),
      name: "Eau staff", price_cents: 200, station: "bar", available: true)
    RateLimit::Policies.fetch(:staff_order).to.times do
      order = staff_restaurant.orders.create!(table: staff_table, status: "received")
      order.order_events.create!(from_status: nil, to_status: "received", actor: "staff")
    end
    sign_in_as
    post "/staff/cart_items", params: { line: { menu_item_id: staff_item.id, qty: 1, note: "", options: {} } }
    request_count_before_post = staff_restaurant.orders.count
    post "/staff/orders", params: { table_id: staff_table.id, idempotency_key: "staff-429-retry-after" }
    assert_response :too_many_requests
    assert_equal request_count_before_post, staff_restaurant.orders.count
    assert_retry_after_header(within: RateLimit::Policies.fetch(:staff_order).within)
  end
end
