require "test_helper"

# COM-130 (T4) — enforcement de l'expiration de l'essai de 14 jours.
# Un restaurant dont `trial_expired?` est vrai ne peut plus accéder au
# back-office /admin/*, au KDS /kitchen* (ni /staff), ni à la carte/commande
# client /r/* : page dédiée « Essai terminé » ou 410 Gone, sans écriture en base
# et sans création de session. Les restaurants sans `trial_ends_at` (seed
# `bipcarte`, pilotes) ne sont jamais concernés.
class TrialExpirationTest < ActionDispatch::IntegrationTest
  setup do
    @restaurant = Restaurant.create!(name: "Essai Expiré", slug: "essai-expire",
      trial_ends_at: 1.hour.ago)
    @user = User.create!(restaurant: @restaurant, email_address: "expire@example.com",
      password: "password123")
    @table = @restaurant.tables.create!(label: "Table 1", token: "token-expire", active: true)
    @category = @restaurant.categories.create!(name: "Kebabs", position: 0)
    @item = @restaurant.menu_items.create!(category: @category, name: "Kebab secret",
      price_cents: 850, station: "cuisine", available: true)
  end

  # Connecte un gérant dont l'essai était encore actif, puis fait expirer
  # l'essai en base : la session existante ne doit plus ouvrir l'espace gérant.
  def sign_in_with_session_then_expire(user)
    restaurant = user.restaurant
    restaurant.update!(trial_ends_at: 1.day.from_now)
    sign_in_as(user)
    restaurant.update!(trial_ends_at: 1.minute.ago)
  end

  test "login d'un restaurant en essai expiré : page Essai terminé, aucune session créée" do
    assert_no_difference -> { Session.count } do
      post "/admin/login", params: { email_address: @user.email_address, password: "password123" }
    end

    assert_response :forbidden
    assert_select "h1", "Essai terminé"
    assert_no_match(/Kebab secret/, response.body)
    assert_nil cookies[:session_id]
  end

  test "un restaurant en essai expiré n'accède plus à /admin ni à ses sous-pages" do
    sign_in_with_session_then_expire(@user)

    [ "/admin", "/admin/menu", "/admin/account", "/admin/settings" ].each do |path|
      counts_before = [ Session.count, Category.count, MenuItem.count, Order.count ]
      get path
      counts_after = [ Session.count, Category.count, MenuItem.count, Order.count ]
      assert_equal counts_before, counts_after, "aucune écriture attendue pour #{path}"

      assert_response :forbidden, "403 attendu pour #{path}"
      assert_select "h1", "Essai terminé"
      assert_no_match(/Kebab secret/, response.body)
    end
  end

  test "un restaurant en essai expiré n'accède plus au KDS ni aux tickets ni au staff" do
    sign_in_with_session_then_expire(@user)

    [ "/kitchen", "/staff" ].each do |path|
      counts_before = [ Session.count, Order.count ]
      get path
      counts_after = [ Session.count, Order.count ]
      assert_equal counts_before, counts_after, "aucune écriture attendue pour #{path}"

      assert_response :forbidden, "403 attendu pour #{path}"
      assert_select "h1", "Essai terminé"
    end

    order = @restaurant.orders.create!(table: @table)
    round = order.order_rounds.create!
    round.order_items.create!(menu_item: @item, name_snapshot: "Kebab secret",
      unit_price_cents: 850, qty: 1, station: "cuisine")

    get "/kitchen/tickets/#{round.id}?station=cuisine"
    assert_response :forbidden
    assert_select "h1", "Essai terminé"
    assert_no_match(/Kebab secret/, response.body)

    patch "/kitchen/orders/#{order.id}/transition", params: { status: "preparing" }
    assert_response :forbidden
    assert_equal "received", order.reload.status
  end

  test "la carte client d'un essai expiré répond 410 Gone sans écrire en base" do
    get "/r/essai-expire/t/token-expire"

    assert_response :gone
    assert_select "h1", "Essai terminé"
    assert_no_match(/Kebab secret/, response.body)
  end

  test "menu_availability d'un essai expiré répond 410 Gone en JSON" do
    get "/r/essai-expire/t/token-expire/menu_availability"

    assert_response :gone
    assert_equal "application/json", response.media_type
    assert response.parsed_body["error"].present?
  end

  test "POST commande d'un essai expiré répond 410 sans créer de commande" do
    assert_no_difference [ "Order.count", "OrderRound.count", "OrderItem.count", "OrderEvent.count" ] do
      post "/r/essai-expire/t/token-expire/orders",
        params: { items: [ { menu_item_id: @item.id, qty: 1 } ] }, as: :json
    end

    assert_response :gone
    assert_equal "application/json", response.media_type
    assert response.parsed_body["error"].present?
  end

  test "suivi et confirmation d'un essai expiré répondent 410 Gone" do
    order = @restaurant.orders.create!(table: @table)

    get "/r/essai-expire/o/#{order.id}"
    assert_response :gone
    assert_select "h1", "Essai terminé"

    get "/r/essai-expire/o/#{order.id}/confirmation"
    assert_response :gone
    assert_select "h1", "Essai terminé"
  end

  test "ajout d'un tour sur un essai expiré répond 410 sans créer de tour" do
    order = @restaurant.orders.create!(table: @table)

    assert_no_difference [ "OrderRound.count", "OrderItem.count" ] do
      post "/r/essai-expire/t/token-expire/o/#{order.id}/rounds",
        params: { items: [ { menu_item_id: @item.id, qty: 1 } ] }, as: :json
    end

    assert_response :gone
    assert response.parsed_body["error"].present?
  end

  test "non-régression : un essai EN COURS garde tous ses accès" do
    @restaurant.update!(trial_ends_at: 5.days.from_now)
    active_user = User.create!(restaurant: @restaurant, email_address: "actif-trial@example.com",
      password: "password123")
    sign_in_as(active_user)

    get "/admin"
    assert_response :success

    get "/kitchen"
    assert_response :success

    get "/r/essai-expire/t/token-expire"
    assert_response :success

    assert_difference -> { Order.count }, 1 do
      post "/r/essai-expire/t/token-expire/orders",
        params: { items: [ { menu_item_id: @item.id, qty: 1 } ] }, as: :json
    end
    assert_response :created
  end

  test "non-régression : le restaurant hors essai (trial_ends_at nil) n'est jamais bloqué" do
    sign_in_as(users(:admin))

    get "/admin"
    assert_response :success

    get "/kitchen"
    assert_response :success
  end
end
