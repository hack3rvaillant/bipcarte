require "test_helper"

# Matrice §5 de la spec rate limiting pour la lecture et les espaces
# authentifiés (T4 / COM-125) :
# - polling disponibilité : 30 GET / 60 s / jeton de table, 429 JSON + Retry-After ;
# - page carte : 60 GET / 60 s / IP, 429 HTML + Retry-After ;
# - espaces authentifiés (KDS, staff, back-office) : 300 requêtes / 60 s /
#   utilisateur connecté, toutes méthodes confondues, 429 HTML + Retry-After ;
# - panne de store : fail_open, requête traitée + log rate_limit.store_unavailable.
class RateLimitReadPathsTest < ActionDispatch::IntegrationTest
  include ActiveSupport::Testing::TimeHelpers

  AVAILABILITY = RateLimit::Policies.fetch(:menu_availability)
  CUSTOMER_MENU = RateLimit::Policies.fetch(:customer_menu)
  ENVELOPE = RateLimit::Policies.fetch(:authenticated_envelope)

  setup do
    @restaurant = restaurants(:bipcarte)
    @table = @restaurant.tables.create!(label: "Table 7", token: "t4-token-7", active: true)
    @other_table = @restaurant.tables.create!(label: "Table 8", token: "t4-token-8", active: true)
    @category = @restaurant.categories.create!(name: "Kebabs", position: 0)
    @eau = @restaurant.menu_items.create!(category: @category, name: "Eau minérale", price_cents: 200,
      station: "bar", available: true)
  end

  def availability_path(token = @table.token)
    "/r/#{@restaurant.slug}/t/#{token}/menu_availability"
  end

  def menu_path(token = @table.token)
    "/r/#{@restaurant.slug}/t/#{token}"
  end

  # --- menu_availability : 30 GET / 60 s / jeton de table -------------------

  test "menu_availability : 30 GET admis, le 31e est refusé en 429 JSON + Retry-After, sans effet de bord" do
    travel_to Time.zone.local(2026, 12, 16, 12, 0, 0) do
      AVAILABILITY.to.times do
        get availability_path
        assert_response :success
      end

      logs = capture_rate_limit_logs { get availability_path }

      assert_response :too_many_requests
      seconds = assert_retry_after_header(within: AVAILABILITY.within)
      body = response.parsed_body
      assert_equal seconds, body["retry_after"]
      assert_match(/Trop de demandes de disponibilité/, body["error"])
      refute body.key?("menu_item_ids"), "un refus ne renvoie aucune donnée de carte"
      assert_equal "application/json", response.media_type
      assert_match(/no-store/, response.headers["Cache-Control"].to_s)

      rejected = logs.find { |entry| entry["event"] == "rate_limit.rejected" }
      assert rejected, "log rate_limit.rejected attendu"
      assert_equal "menu_availability", rejected["policy"]
      assert_equal 30, rejected["to"]
      assert_equal 31, rejected["count"]
      assert_equal 60, rejected["within"]
      assert_equal RateLimit::Log.key_hash(@table.token), rejected["key_hash"]
      refute_includes logs.to_json, @table.token
    end
  end

  test "menu_availability : un polling normal à 12 GET/min sur 2 min n'est jamais refusé" do
    travel_to Time.zone.local(2026, 12, 16, 12, 0, 0) do
      24.times do
        get availability_path
        assert_response :success
        travel 5.seconds
      end
    end
  end

  test "menu_availability : la clé est le jeton de table (isolation entre tables)" do
    AVAILABILITY.to.times { get availability_path(@table.token) }
    get availability_path(@table.token)
    assert_response :too_many_requests

    get availability_path(@other_table.token)
    assert_response :success

    get availability_path(@table.token)
    assert_response :too_many_requests
  end

  test "menu_availability : la fenêtre expire après 60 s" do
    travel_to Time.zone.local(2026, 12, 16, 12, 0, 0) do
      AVAILABILITY.to.times { get availability_path }
      get availability_path
      assert_response :too_many_requests

      travel 61.seconds
      get availability_path
      assert_response :success
    end
  end

  test "menu_availability : store indisponible ⇒ fail_open, réponse traitée + log" do
    logs = capture_rate_limit_logs do
      with_unavailable_cache_store do
        get availability_path
      end
    end

    assert_response :success
    assert_includes response.parsed_body["menu_item_ids"], @eau.id

    entry = logs.find { |log| log["event"] == "rate_limit.store_unavailable" }
    assert entry, "log rate_limit.store_unavailable attendu"
    assert_equal "menu_availability", entry["policy"]
    assert_equal "fail_open", entry["decision"]
    refute_includes logs.to_json, @table.token
  end

  # --- page carte : 60 GET / 60 s / IP --------------------------------------

  test "page carte : 60 GET admis, le 61e est refusé en 429 HTML + Retry-After, sans écriture" do
    travel_to Time.zone.local(2026, 12, 16, 12, 0, 0) do
      CUSTOMER_MENU.to.times do
        get menu_path
        assert_response :success
      end

      logs = capture_rate_limit_logs do
        assert_no_difference([ "Order.count", "Table.count", "MenuItem.count" ]) do
          get menu_path
        end
      end

      assert_response :too_many_requests
      assert_retry_after_header(within: CUSTOMER_MENU.within)
      assert_match(/\A<!DOCTYPE html>/i, response.body)
      assert_select "html[lang='fr-FR']"
      assert_select "h1", "Trop de requêtes"
      assert_includes response.body, I18n.t("bipcarte.rate_limit.customer_menu")

      rejected = logs.find { |entry| entry["event"] == "rate_limit.rejected" }
      assert rejected, "log rate_limit.rejected attendu"
      assert_equal "customer_menu", rejected["policy"]
      assert_equal 60, rejected["to"]
      assert_equal 61, rejected["count"]
      assert_equal 60, rejected["within"]
      refute_includes logs.to_json, "127.0.0.1"
    end
  end

  test "page carte : un refus intervient avant les lookups (token inconnu ⇒ 429, pas 404)" do
    CUSTOMER_MENU.to.times { get menu_path }
    get menu_path
    assert_response :too_many_requests

    get menu_path("token-inexistant")
    assert_response :too_many_requests
  end

  test "page carte : la clé est l'IP (isolation entre clients)" do
    ip_a = "203.0.113.10"
    ip_b = "203.0.113.20"
    CUSTOMER_MENU.to.times { get menu_path, env: { "REMOTE_ADDR" => ip_a } }

    get menu_path, env: { "REMOTE_ADDR" => ip_a }
    assert_response :too_many_requests

    get menu_path, env: { "REMOTE_ADDR" => ip_b }
    assert_response :success
  end

  test "page carte : la fenêtre expire après 60 s" do
    travel_to Time.zone.local(2026, 12, 16, 12, 0, 0) do
      CUSTOMER_MENU.to.times { get menu_path }
      get menu_path
      assert_response :too_many_requests

      travel 61.seconds
      get menu_path
      assert_response :success
    end
  end

  test "page carte : store indisponible ⇒ fail_open, carte rendue + log" do
    logs = capture_rate_limit_logs do
      with_unavailable_cache_store do
        get menu_path
      end
    end

    assert_response :success
    assert_select "main.customer-menu"

    entry = logs.find { |log| log["event"] == "rate_limit.store_unavailable" }
    assert entry, "log rate_limit.store_unavailable attendu"
    assert_equal "customer_menu", entry["policy"]
    assert_equal "fail_open", entry["decision"]
    refute_includes logs.to_json, "127.0.0.1"
  end

  # --- espaces authentifiés : 300 requêtes / 60 s / utilisateur -------------

  test "espaces authentifiés : 300 requêtes réparties KDS/staff/admin admises, la 301e est refusée en 429 HTML + Retry-After" do
    sign_in_as
    order = @restaurant.orders.create!(table: @table, status: "received")

    travel_to Time.zone.local(2026, 12, 16, 12, 0, 0) do
      100.times do
        get "/admin"
        assert_response :success
      end
      100.times do
        get "/staff"
        assert_response :success
      end
      100.times do
        get "/kitchen"
        assert_response :success
      end

      logs = capture_rate_limit_logs { get "/admin" }

      assert_response :too_many_requests
      assert_retry_after_header(within: ENVELOPE.within)
      assert_match(/\A<!DOCTYPE html>/i, response.body)
      assert_select "html[lang='fr-FR']"
      assert_select "h1", "Trop de requêtes"
      assert_includes response.body, I18n.t("bipcarte.rate_limit.authenticated_envelope")
      assert_no_match(/admin-login/, response.body)

      rejected = logs.find { |entry| entry["event"] == "rate_limit.rejected" }
      assert rejected, "log rate_limit.rejected attendu"
      assert_equal "authenticated_envelope", rejected["policy"]
      assert_equal 300, rejected["to"]
      assert_equal 301, rejected["count"]
      assert_equal 60, rejected["within"]
      assert_equal RateLimit::Log.key_hash(users(:admin).id), rejected["key_hash"]
      refute_includes logs.to_json, users(:admin).email_address

      # KDS transitions soumises à la même enveloppe : refus avant toute transition.
      assert_no_changes -> { order.reload.status } do
        patch "/kitchen/orders/#{order.id}/transition", params: { status: "preparing" }
      end
      assert_response :too_many_requests

      # Écriture back-office/staff sous enveloppe : refus avant toute création.
      assert_no_difference([ "Table.count", "Order.count" ]) do
        post "/admin/tables", params: { table: { label: "Table hors quota" } }
        assert_response :too_many_requests
      end
    end
  end

  test "espaces authentifiés : la page Tester est couverte par l'enveloppe utilisateur, sans compteur dédié" do
    sign_in_as

    travel_to Time.zone.local(2026, 12, 16, 12, 0, 0) do
      ENVELOPE.to.times do
        get "/admin"
        assert_response :success
      end

      logs = capture_rate_limit_logs { get "/admin/tester" }

      assert_response :too_many_requests
      rejected = logs.find { |entry| entry["event"] == "rate_limit.rejected" }
      assert rejected, "log rate_limit.rejected attendu"
      assert_equal "authenticated_envelope", rejected["policy"]
      assert_equal 301, rejected["count"]
    end
  end

  test "espaces authentifiés : l'enveloppe d'un utilisateur ne fuit pas vers un autre utilisateur" do
    other_user = User.create!(email_address: "autre@bipcarte.fr", password: "password123",
      restaurant: @restaurant)
    sign_in_as
    ENVELOPE.to.times { get "/admin" }
    get "/admin"
    assert_response :too_many_requests

    delete "/admin/logout"
    sign_in_as(other_user)

    get "/admin"
    assert_response :success
  end

  test "espaces authentifiés : les requêtes non authentifiées ne consomment pas le compteur utilisateur" do
    admin = users(:admin)

    logs = capture_rate_limit_logs do
      %w[/admin /staff /kitchen].each do |path|
        5.times do
          get path
          assert_redirected_to "/admin/login"
        end
      end
    end

    assert_empty logs.select { |entry| entry["policy"] == "authenticated_envelope" },
      "aucune requête rate_limit ne doit être journalisée sans session"

    sign_in_as(admin)
    logs = capture_rate_limit_logs { get "/admin" }
    assert_response :success
    allowed = logs.find { |entry| entry["event"] == "rate_limit.allowed" &&
                                entry["policy"] == "authenticated_envelope" }
    assert allowed, "log rate_limit.allowed attendu après connexion"
    assert_equal 1, allowed["count"]
  end

  test "espaces authentifiés : la fenêtre expire après 60 s" do
    sign_in_as
    travel_to Time.zone.local(2026, 12, 16, 12, 0, 0) do
      ENVELOPE.to.times { get "/admin" }
      get "/admin"
      assert_response :too_many_requests

      travel 61.seconds
      get "/admin"
      assert_response :success
    end
  end

  test "espaces authentifiés : store indisponible ⇒ fail_open, KDS/staff/admin traités + log" do
    sign_in_as
    logs = capture_rate_limit_logs do
      with_unavailable_cache_store do
        get "/admin"
        assert_response :success
        get "/staff"
        assert_response :success
        get "/kitchen"
        assert_response :success
      end
    end

    entries = logs.select { |entry| entry["event"] == "rate_limit.store_unavailable" &&
                                    entry["policy"] == "authenticated_envelope" }
    assert_equal 3, entries.size
    assert entries.all? { |entry| entry["decision"] == "fail_open" }
    refute_includes logs.to_json, users(:admin).email_address
  end
end
