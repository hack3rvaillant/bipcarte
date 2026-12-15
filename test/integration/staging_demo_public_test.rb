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

  test "a bis) GET /demo résout la première table active dynamiquement, sans dépendre du libellé" do
    @table1.update!(label: "Comptoir")

    with_staging_env do
      get "/demo"
      assert_response :found
      assert_redirected_to "/r/bipcarte/t/#{@table1.token}"
    end
  end

  test "a ter) GET /demo répond 404 quand aucune table active n'existe" do
    @restaurant.tables.update_all(active: false)

    with_staging_env do
      get "/demo"
      assert_response :not_found
    end
  end

  test "a quater) HEAD sur une route publique de démo n'est pas bloqué par Basic Auth" do
    with_staging_env do
      head "/r/bipcarte/t/#{@table1.token}"
      assert_response :success
      assert_equal "noindex, nofollow", response.headers["X-Robots-Tag"]

      head "/demo"
      assert_response :found
    end
  end

  test "a quinquies) sans restaurant démo, /demo répond 404 et /r/bipcarte/* reste protégé" do
    @restaurant.destroy!

    with_staging_env do
      get "/demo"
      assert_response :not_found

      get "/r/bipcarte/t/#{@table1.token}"
      assert_response :unauthorized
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

  test "b ter) ajout de tour (F07) : POST rounds ouvert en démo pour la table propriétaire de la commande" do
    order = @restaurant.orders.create!(table: @table1)
    order.order_rounds.create!
    @restaurant.menu_items.create!(category: @category, name: "Kebab", price_cents: 800,
      station: "cuisine", position: 1, available: true)
    items = [ { menu_item_id: @eau.id, qty: 1 } ]

    with_staging_env do
      travel 6.seconds do
        assert_difference -> { OrderRound.count }, 1 do
          post "/r/bipcarte/t/#{@table1.token}/o/#{order.id}/rounds", params: { items: items }, as: :json
        end
      end
      assert_response :created
      assert_equal "noindex, nofollow", response.headers["X-Robots-Tag"]
      assert_equal 2, order.order_rounds.count

      # Commande d'une autre table de bipcarte avec le token de table1 : 401, aucun tour.
      autre_table_order = @restaurant.orders.create!(table: @table2)
      autre_table_order.order_rounds.create!
      assert_no_difference -> { OrderRound.count } do
        post "/r/bipcarte/t/#{@table1.token}/o/#{autre_table_order.id}/rounds",
             params: { items: items }, as: :json
      end
      assert_response :unauthorized

      # Commande d'un autre restaurant : 401, aucun tour.
      autre_order = @autre.orders.create!(table: @autre_table)
      assert_no_difference -> { OrderRound.count } do
        post "/r/bipcarte/t/#{@table1.token}/o/#{autre_order.id}/rounds",
             params: { items: items }, as: :json
      end
      assert_response :unauthorized

      # Table inactive de bipcarte : 401.
      post "/r/bipcarte/t/#{@inactive_table.token}/o/#{order.id}/rounds",
           params: { items: items }, as: :json
      assert_response :unauthorized
    end
  end

  test "b quater) sans STAGING_DEMO_PUBLIC, POST rounds reste protégé" do
    order = @restaurant.orders.create!(table: @table1)
    order.order_rounds.create!

    with_staging_env(demo_public: nil) do
      post "/r/bipcarte/t/#{@table1.token}/o/#{order.id}/rounds",
           params: { items: [ { menu_item_id: @eau.id, qty: 1 } ] }, as: :json
      assert_response :unauthorized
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
        "/service-worker",
        "/admin/menu",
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

      post "/r/bipcarte/t/#{@inactive_table.token}/o/#{order.id}/rounds",
           params: { items: [ { menu_item_id: @eau.id, qty: 1 } ] }, as: :json
      assert_response :unauthorized

      post "/staff/orders", params: { items: [] }, as: :json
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

  test "g) /kitchen/demo ne rend aucun bouton/formulaire de transition, aucun lien imprimable ni bandeau reconnexion" do
    order = @restaurant.orders.create!(table: @table1)
    round = order.order_rounds.create!
    round.order_items.create!(menu_item: @eau, name_snapshot: "Eau minérale", unit_price_cents: 200,
      qty: 1, station: "bar")

    %w[received preparing ready].each do |status|
      order.update!(status: status)

      with_staging_env do
        get "/kitchen/demo"

        assert_response :success
        assert_select "article.kitchen-card", count: 1
        assert_select "form[action*='transition']", count: 0
        assert_select "button.kitchen-action", count: 0
        assert_select "a.ticket-link", count: 0
        assert_select ".kitchen-connection", count: 0
        assert_select "[data-kds-screen-target='banner']", count: 0
      end
    end
  end

  test "h) /manifest et /service-worker restent protégés en staging et 200 hors staging" do
    with_staging_env do
      %w[/manifest /service-worker].each do |path|
        get path
        assert_response :unauthorized, "#{path} doit rester protégé en staging"
      end
    end

    get "/manifest"
    assert_response :success
    get "/service-worker"
    assert_response :success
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
