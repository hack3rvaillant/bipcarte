require "test_helper"

# Retry-After et journalisation de l'étage base (PlaceOrder) : le seuil reste
# celui du registre, le refus porte le temps restant avant la fin de fenêtre.
class PlaceOrderRateLimitRetryAfterTest < ActiveSupport::TestCase
  setup do
    @restaurant = Restaurant.create!(name: "Kebab du Coin", slug: "retry-after-resto")
    @table = @restaurant.tables.create!(label: "Table 1", active: true)
    @category = @restaurant.categories.create!(name: "Boissons", position: 0)
    @eau = @restaurant.menu_items.create!(category: @category, name: "Eau minérale", price_cents: 200,
      station: "bar", available: true)
  end

  def place(actor: "client", key: nil)
    PlaceOrder.new(table: @table, items: [ { "menu_item_id" => @eau.id, "qty" => 1 } ],
      idempotency_key: key, actor: actor).call
  end

  test "refus client : retry_after entre 1 et 5 s, décroît avec le temps, 0 après la fenêtre" do
    assert place.success?

    logs = capture_rate_limit_logs do
      result = place(key: "seconde-cle")
      assert result.rate_limited?
      assert_includes 1..5, result.retry_after
    end

    rejected = logs.find { |entry| entry["event"] == "rate_limit.rejected" }
    assert rejected
    assert_equal "customer_order", rejected["policy"]
    assert_equal "rate_limited", rejected["decision"]
    assert_equal result_retry_after(logs), rejected["retry_after"]
    assert_not_includes logs.to_json, "seconde-cle"

    travel_to(Time.current + 4.seconds) do
      later = place(key: "troisieme-cle")
      assert later.rate_limited?
      assert_includes 1..2, later.retry_after
    end

    travel_to(Time.current + 6.seconds) do
      assert place(key: "quatrieme-cle").success?
    end
  end

  test "refus staff : retry_after entre 1 et 60 s, journalisé avec la politique staff_order" do
    RateLimit::Policies.fetch(:staff_order).to.times do
      order = @restaurant.orders.create!(table: @table, status: "received")
      order.order_events.create!(from_status: nil, to_status: "received", actor: "staff")
    end

    logs = capture_rate_limit_logs do
      result = place(actor: "staff", key: "staff-refus")
      assert result.rate_limited?
      assert_includes 1..60, result.retry_after
    end

    rejected = logs.find { |entry| entry["event"] == "rate_limit.rejected" }
    assert rejected
    assert_equal "staff_order", rejected["policy"]
    assert_equal 30, rejected["to"]
    assert_equal 60, rejected["within"]
    assert_match(/\A[0-9a-f]{16}\z/, rejected["key_hash"])
    assert_not_includes logs.to_json, @restaurant.name
  end

  test "les alias de seuils restent alignés sur le registre" do
    assert_equal RateLimit::Policies.fetch(:customer_order).within, PlaceOrder::RATE_LIMIT_WINDOW
    assert_equal RateLimit::Policies.fetch(:staff_order).to, PlaceOrder::STAFF_RATE_LIMIT_MAX
  end

  test "le seuil client vient réellement du registre : avec to: 2, 2 commandes passent, la 3e est refusée" do
    policy = RateLimit::Policies::Policy.new(name: :customer_order_test, to: 2, within: 5,
      storage: :database, key: :table_id, fail_mode: :fail_closed, response: :json_429)
    service = PlaceOrder.new(table: @table, items: [ { "menu_item_id" => @eau.id, "qty" => 1 } ])

    assert_nil service.send(:client_rate_limit_state, policy: policy)

    @restaurant.orders.create!(table: @table, status: "received")
    assert_nil service.send(:client_rate_limit_state, policy: policy), "la 2e commande doit être admise"

    @restaurant.orders.create!(table: @table, status: "received")
    state = service.send(:client_rate_limit_state, policy: policy)
    assert state, "la 3e commande doit être refusée"
    assert_equal 2, state[:count]
  end

  private

  def result_retry_after(logs)
    logs.find { |entry| entry["event"] == "rate_limit.rejected" }["retry_after"]
  end
end
