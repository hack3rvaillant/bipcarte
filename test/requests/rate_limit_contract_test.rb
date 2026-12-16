require "test_helper"

# Contrat HTTP commun du rate limiting (spec §2.3, matrice §5 points 1, 2, 4)
# sur les 4 surfaces existantes : Retry-After sur chaque refus, corps JSON
# { error, retry_after }, comportement de panne du store (fail_closed 503 pour
# le login, fail_open journalisé pour la démo).
class RateLimitContractTest < ActionDispatch::IntegrationTest
  setup do
    @restaurant = restaurants(:bipcarte)
    @table = @restaurant.tables.create!(label: "Table 7", token: "contrat-token-7", active: true)
    @category = @restaurant.categories.create!(name: "Kebabs", position: 0)
    @eau = @restaurant.menu_items.create!(category: @category, name: "Eau minérale", price_cents: 200,
      station: "bar", available: true)
  end

  def post_order(key: nil)
    headers = {}
    headers["Idempotency-Key"] = key if key
    post "/r/#{@restaurant.slug}/t/contrat-token-7/orders",
      params: { items: [ { menu_item_id: @eau.id, qty: 1 } ] }, headers: headers, as: :json
  end

  test "commande client 429 : JSON { error, retry_after } + en-tête Retry-After cohérent avec 5 s" do
    post_order
    assert_response :created

    logs = capture_rate_limit_logs { post_order(key: "seconde-commande") }

    assert_response :too_many_requests
    seconds = assert_retry_after_header(within: 5)
    body = response.parsed_body
    assert_equal seconds, body["retry_after"]
    assert_match(/patienter/, body["error"])

    rejected = logs.find { |entry| entry["event"] == "rate_limit.rejected" }
    assert rejected, "log rate_limit.rejected attendu"
    assert_equal "customer_order", rejected["policy"]
    assert_equal "rate_limited", rejected["decision"]
    assert_equal 1, rejected["to"]
    assert_equal 5, rejected["within"]
    assert_match(/\A[0-9a-f]{16}\z/, rejected["key_hash"])
    assert_not_includes logs.to_json, "seconde-commande"
  end

  test "commande client 429 : aucune écriture au-delà du seuil" do
    post_order
    assert_response :created

    assert_no_difference([ "Order.count", "OrderEvent.count" ]) do
      post_order(key: "refusee")
    end
    assert_response :too_many_requests
  end

  test "commande staff 429 : rendu HTML + en-tête Retry-After cohérent avec 60 s" do
    table = @restaurant.tables.create!(label: "Table staff", token: "contrat-staff", active: true)
    RateLimit::Policies.fetch(:staff_order).to.times do
      order = @restaurant.orders.create!(table: table, status: "received")
      order.order_events.create!(from_status: nil, to_status: "received", actor: "staff")
    end

    sign_in_as
    post "/staff/cart_items", params: { line: { menu_item_id: @eau.id, qty: 1, note: "", options: {} } }

    logs = capture_rate_limit_logs do
      assert_no_difference("Order.count") do
        post "/staff/orders", params: { table_id: table.id, idempotency_key: "contrat-staff-429" }
      end
    end

    assert_response :too_many_requests
    assert_retry_after_header(within: 60)
    assert_select ".staff-alert", text: /patienter/

    rejected = logs.find { |entry| entry["event"] == "rate_limit.rejected" }
    assert rejected
    assert_equal "staff_order", rejected["policy"]
    assert_equal 30, rejected["to"]
    assert_equal 60, rejected["within"]
  end

  test "login admin : le 11e POST répond 429 avec Retry-After cohérent avec 3 minutes" do
    RateLimit::Policies.fetch(:admin_login_ip).to.times do |i|
      post admin_login_path, params: { email_address: "test#{i}@bipcarte.fr", password: "mauvais-password" }
      assert_response :unprocessable_entity
    end

    assert_no_difference("Session.count") do
      post admin_login_path, params: { email_address: users(:admin).email_address, password: "password123" }
    end

    assert_response :too_many_requests
    assert_retry_after_header(within: 180)
    assert_select "h1", "Trop de tentatives"
  end

  test "login admin : store indisponible (increment nil) ⇒ 503 fail-closed, sans session ni redirection" do
    logs = capture_rate_limit_logs do
      with_unavailable_cache_store do
        assert_no_difference("Session.count") do
          post admin_login_path, params: { email_address: users(:admin).email_address, password: "password123" }
        end
      end
    end

    assert_response :service_unavailable
    assert_retry_after_header(within: 180)
    assert_match(/\A<!DOCTYPE html>/i, response.body)
    assert_select "html[lang='fr-FR']"
    assert_select "head meta[charset]"
    assert_select "head meta[name='viewport']"
    assert_select "head title", text: "Service momentanément indisponible"
    assert_includes response.body, "Le service est momentanément indisponible."
    assert_no_match(/Email ou mot de passe incorrect/, response.body)

    get "/admin"
    assert_redirected_to "/admin/login"

    entry = logs.find { |log| log["event"] == "rate_limit.store_unavailable" }
    assert entry, "log rate_limit.store_unavailable attendu"
    assert_equal "admin_login_ip", entry["policy"]
    assert_equal "fail_closed", entry["decision"]
    assert_not_includes logs.to_json, "127.0.0.1"
    assert_not_includes logs.to_json, users(:admin).email_address
  end

  test "démo : le 6e POST redirige en 303 + flash avec Retry-After cohérent avec 10 minutes" do
    with_env("DEMO_NOTIFICATION_EMAIL" => nil, "LANDING_CONTACT_EMAIL" => "demo@bipcarte.fr") do
      5.times do |i|
        post demo_requests_path, params: { demo_request: valid_demo_params(restaurant_name: "Resto #{i}") }
        assert_response :see_other
      end

      assert_no_difference("DemoRequest.count") do
        post demo_requests_path, params: { demo_request: valid_demo_params(restaurant_name: "Resto 6") }
      end

      assert_response :see_other
      assert_redirected_to "/#demo"
      assert_retry_after_header(within: 600)
      assert_equal I18n.t("bipcarte.flash.demo_requests.rate_limited", email: "demo@bipcarte.fr"), flash[:alert]
    end
  end

  test "démo : store indisponible (increment nil) ⇒ fail_open, requête traitée + log sans PII" do
    with_env("DEMO_NOTIFICATION_EMAIL" => nil) do
      logs = capture_rate_limit_logs do
        with_unavailable_cache_store do
          assert_difference("DemoRequest.count", 1) do
            post demo_requests_path,
              params: { demo_request: valid_demo_params },
              env: { "REMOTE_ADDR" => "203.0.113.77" }
          end
        end
      end

      assert_response :see_other
      assert_redirected_to "/#demo"

      entry = logs.find { |log| log["event"] == "rate_limit.store_unavailable" }
      assert entry, "log rate_limit.store_unavailable attendu"
      assert_equal "demo_request_ip", entry["policy"]
      assert_equal "fail_open", entry["decision"]
      assert_not_includes logs.to_json, "203.0.113.77"
    end
  end

  private

  def valid_demo_params(overrides = {})
    {
      restaurant_name: "Kebab du Coin",
      city: "Saint-Médard-en-Jalles",
      contact: "06 12 34 56 78",
      message: "15 tables, une imprimante 80 mm.",
      consent: "1"
    }.merge(overrides)
  end

  def with_env(vars)
    previous = ENV.to_h.slice(*vars.keys)
    vars.each { |key, value| value.nil? ? ENV.delete(key) : ENV[key] = value }
    yield
  ensure
    vars.each_key { |key| previous.key?(key) ? ENV[key] = previous[key] : ENV.delete(key) }
  end
end
