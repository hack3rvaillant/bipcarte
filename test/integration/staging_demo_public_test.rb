require "test_helper"

# COM-108 : démo autonome publique sur staging (STAGING_PROTECTED + STAGING_DEMO_PUBLIC).
# Seuls le restaurant `bipcarte`, ses tables actives et la vue cuisine LECTURE SEULE
# sont ouverts sans Basic Auth ; tout le reste reste protégé.
class StagingDemoPublicTest < ActionDispatch::IntegrationTest
  setup do
    @restaurant = Restaurant.create!(name: "Kebab du Coin", slug: "bipcarte")
    @table1 = @restaurant.tables.create!(label: "Table 1", token: "token-demo-1", active: true)
    @table2 = @restaurant.tables.create!(label: "Table 2", token: "token-demo-2", active: true)
    @inactive_table = @restaurant.tables.create!(label: "Table 3", token: "token-demo-inactive", active: false)
    @category = @restaurant.categories.create!(name: "Boissons", position: 0)
    @eau = @restaurant.menu_items.create!(category: @category, name: "Eau minérale", price_cents: 200,
      station: "bar", position: 0, available: true)

    @autre = Restaurant.create!(name: "Autre Resto", slug: "autre")
    @autre_table = @autre.tables.create!(label: "Table 1", token: "token-autre-1", active: true)
  end

  def post_order(token: "token-demo-1", key: nil, slug: "bipcarte")
    headers = {}
    headers["Idempotency-Key"] = key if key
    post "/r/#{slug}/t/#{token}/orders",
         params: { items: [ { menu_item_id: @eau.id, qty: 1 } ] }, headers: headers, as: :json
  end

  test "a) GET /demo redirige vers la carte de la table 1 active, lisible sans identifiants" do
    with_staging_env do
      get "/demo"

      assert_response :found
      assert_redirected_to "/r/bipcarte/t/#{@table1.token}"
      assert_equal "noindex, nofollow", response.headers["X-Robots-Tag"]

      follow_redirect!
      assert_response :success
      assert_select "p.menu-restaurant-name", "Kebab du Coin"
      assert_select "meta[name='robots'][content='noindex, nofollow']"
      assert_equal "noindex, nofollow", response.headers["X-Robots-Tag"]
    end
  end

  test "a bis) GET /demo résout la table 1 dynamiquement (aucun token hardcodé) et 404 sans elle" do
    @table1.update!(active: false)

    with_staging_env do
      get "/demo"
      assert_response :not_found
    end
  end

  test "b) commande sans identifiants puis ticket visible dans /kitchen/demo (lecture seule)" do
    with_staging_env do
      assert_difference -> { Order.count }, 1 do
        post_order
      end
      assert_response :created
      order = Order.last
      assert_equal @table1, order.table

      get "/kitchen/demo"

      assert_response :success
      assert_equal "noindex, nofollow", response.headers["X-Robots-Tag"]
      assert_select "meta[name='robots'][content='noindex, nofollow']"
      assert_select "#kitchen_board #kitchen_order_#{order.id}" do
        assert_select ".kitchen-ticket-number", order.ticket_label
        assert_select ".kitchen-table", "Table 1"
      end
    end
  end

  test "b bis) la carte et le suivi de commande sont publics pour le slug bipcarte et une table active" do
    with_staging_env do
      get "/r/bipcarte/t/#{@table2.token}"
      assert_response :success

      get "/r/bipcarte/t/#{@table2.token}/menu_availability", as: :json
      assert_response :success
      assert_equal "noindex, nofollow", response.headers["X-Robots-Tag"]

      post_order(token: @table2.token)
      assert_response :created
      order = Order.last

      get "/r/bipcarte/o/#{order.id}/confirmation"
      assert_response :success
      assert_select "meta[name='robots'][content='noindex, nofollow']"

      get "/r/bipcarte/o/#{order.id}"
      assert_response :success
      assert_select "meta[name='robots'][content='noindex, nofollow']"
    end
  end

  test "c) rate-limit 1 commande/5 s/table et idempotence restent actifs en démo publique" do
    with_staging_env do
      assert_difference -> { Order.count }, 1 do
        post_order(key: "cle-demo-double-tap")
        assert_response :created
        post_order(key: "cle-demo-double-tap")
        assert_response :created
      end

      # Une autre clé immédiatement après : toujours 429 (rate-limit inchangé).
      assert_no_difference -> { Order.count } do
        post_order(key: "cle-demo-autre")
      end
      assert_response :too_many_requests
    end
  end

  test "d) toutes les autres routes restent en 401 sans identifiants" do
    order = @restaurant.orders.create!(table: @table1)
    round = order.order_rounds.create!
    autre_order = @autre.orders.create!(table: @autre_table)

    with_staging_env do
      paths = [
        "/kitchen",
        "/admin",
        "/staff",
        "/display",
        "/manifest",
        "/styleguide",
        "/r/autre/t/#{@autre_table.token}",
        "/r/autre/o/#{autre_order.id}",
        "/r/autre/o/#{autre_order.id}/confirmation",
        "/r/bipcarte/t/#{@inactive_table.token}",
        "/r/bipcarte/t/#{@inactive_table.token}/menu_availability",
        "/r/bipcarte/o/#{autre_order.id}"
      ]
      paths.each do |path|
        get path
        assert_response :unauthorized, "#{path} devrait rester protégé par Basic Auth"
      end

      patch "/kitchen/orders/#{order.id}/transition", params: { status: "preparing" }
      assert_response :unauthorized
      assert_equal "received", order.reload.status

      get "/kitchen/tickets/#{round.id}", params: { station: "bar" }
      assert_response :unauthorized

      post "/r/bipcarte/t/#{@inactive_table.token}/orders",
           params: { items: [ { menu_item_id: @eau.id, qty: 1 } ] }, as: :json
      assert_response :unauthorized
    end
  end

  test "e) sans STAGING_DEMO_PUBLIC, /demo, /r/bipcarte/* et /kitchen/demo restent protégés" do
    with_staging_env(demo_public: nil) do
      %w[/demo /kitchen/demo /r/bipcarte/t/token-demo-1].each do |path|
        get path
        assert_response :unauthorized, "#{path} ne doit pas être public sans STAGING_DEMO_PUBLIC"
      end

      post "/r/bipcarte/t/token-demo-1/orders",
           params: { items: [ { menu_item_id: @eau.id, qty: 1 } ] }, as: :json
      assert_response :unauthorized
    end
  end

  test "e bis) sans STAGING_PROTECTED, la démo publique n'est pas ouverte" do
    with_staging_env(protected: nil) do
      get "/demo"
      assert_response :not_found

      get "/kitchen/demo"
      assert_response :redirect
      assert_redirected_to "/admin/login"
    end
  end

  test "f) les réponses publiques de démo portent X-Robots-Tag noindex, nofollow" do
    with_staging_env do
      get "/kitchen/demo"
      assert_response :success
      assert_equal "noindex, nofollow", response.headers["X-Robots-Tag"]

      get "/r/bipcarte/t/#{@table1.token}"
      assert_response :success
      assert_equal "noindex, nofollow", response.headers["X-Robots-Tag"]
    end
  end

  test "g) /kitchen/demo ne rend aucun bouton/formulaire de transition ni lien de ticket imprimable" do
    order = @restaurant.orders.create!(table: @table1)
    round = order.order_rounds.create!
    round.order_items.create!(menu_item: @eau, name_snapshot: "Eau minérale", unit_price_cents: 200,
      qty: 1, station: "bar")

    with_staging_env do
      get "/kitchen/demo"

      assert_response :success
      assert_select "article.kitchen-card", count: 1
      assert_select "form[action*='transition']", count: 0
      assert_select "button.kitchen-action", count: 0
      assert_select "a.ticket-link", count: 0
    end
  end

  private
    def with_staging_env(protected: "true", demo_public: "true")
      keys = %w[STAGING_PROTECTED STAGING_DEMO_PUBLIC STAGING_BASIC_AUTH_USER STAGING_BASIC_AUTH_PASSWORD]
      previous = ENV.to_h.slice(*keys)
      ENV["STAGING_PROTECTED"] = protected
      if demo_public.nil?
        ENV.delete("STAGING_DEMO_PUBLIC")
      else
        ENV["STAGING_DEMO_PUBLIC"] = demo_public
      end
      ENV["STAGING_BASIC_AUTH_USER"] = "staging"
      ENV["STAGING_BASIC_AUTH_PASSWORD"] = "secret-test"
      yield
    ensure
      keys.each { |key| previous.key?(key) ? ENV[key] = previous[key] : ENV.delete(key) }
    end
end
