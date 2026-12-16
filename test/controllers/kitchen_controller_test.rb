require "test_helper"

class KitchenControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  setup do
    @restaurant = restaurants(:bipcarte)
    @table = @restaurant.tables.create!(label: "Table 7", token: "kitchen-token-7")
    @category = @restaurant.categories.create!(name: "Kebabs", position: 0)
    @kebab = @restaurant.menu_items.create!(category: @category, name: "Kebab classique", price_cents: 850,
      station: "cuisine", allergens: %w[gluten lait])
    @coca = @restaurant.menu_items.create!(category: @category, name: "Coca", price_cents: 250, station: "bar")
  end

  def create_order(table: @table, restaurant: @restaurant, with_items: true)
    order = restaurant.orders.create!(table: table)
    if with_items
      round = order.order_rounds.create!
      round.order_items.create!(menu_item: @kebab, name_snapshot: "Kebab classique", unit_price_cents: 850, qty: 2,
        station: "cuisine", note: "Sans oignons",
        options_snapshot: [ { "group_name" => "Taille", "name" => "XXL", "price_delta_cents" => 250 } ])
      round.order_items.create!(menu_item: @coca, name_snapshot: "Coca", unit_price_cents: 250, qty: 1, station: "bar")
    end
    order
  end

  test "GET /kitchen sans session redirige vers la connexion gérant" do
    get kitchen_path

    assert_response :redirect
    assert_redirected_to "/admin/login"
  end

  test "PATCH transition sans session redirige vers la connexion gérant" do
    order = create_order

    patch kitchen_order_transition_path(order), params: { status: "preparing" }

    assert_response :redirect
    assert_redirected_to "/admin/login"
    assert_equal "received", order.reload.status
  end

  test "GET /kitchen sans session mémorise la destination et y revient après connexion gérant" do
    get "/kitchen"
    assert_response :redirect
    assert_redirected_to "/admin/login"

    sign_in_as

    assert_response :redirect
    assert_redirected_to "/kitchen"

    get "/kitchen"
    assert_response :success
    assert_select "h1", "Cuisine"
  end

  test "GET /kitchen rend l'écran cuisine une fois connecté" do
    sign_in_as

    get "/kitchen"

    assert_response :success
    assert_equal "text/html", response.media_type
    assert_select "h1", "Cuisine"
    assert_select "title", /Cuisine/
  end

  test "affiche les commandes du jour actives, la plus récente en tête, avec tous les détails" do
    ancienne = create_order(table: @restaurant.tables.create!(label: "Table 1", token: "kitchen-token-1"))
    recente = create_order
    hier = @restaurant.orders.create!(table: @table, ticket_date: Date.yesterday)
    servie = create_order
    servie.transition_to!("preparing", actor: "staff")
    servie.transition_to!("ready", actor: "staff")
    servie.transition_to!("served", actor: "staff")

    sign_in_as
    get kitchen_path

    assert_response :success
    assert_select "h2.kitchen-column-title", text: /Nouvelles/
    assert_select "h2.kitchen-column-title", text: /En préparation/
    assert_select "h2.kitchen-column-title", text: /Prêtes/

    assert_select "#kitchen_column_received article.kitchen-card", count: 2
    assert_operator response.body.index(recente.ticket_label), :<, response.body.index(ancienne.ticket_label),
      "la commande la plus récente doit être en tête"

    assert_select "#kitchen_order_#{recente.id}" do
      assert_select ".kitchen-ticket-number", recente.ticket_label
      assert_select ".kitchen-table", "Table 7"
      assert_select ".kitchen-round-title", "Tour 1"
      assert_select ".kitchen-line", text: /2 ×\s*Kebab classique/
      assert_select ".kitchen-options", text: /XXL/
      assert_select ".kitchen-note", text: /Sans oignons/
      assert_select ".allergen-badge", text: "Gluten"
      assert_select ".allergen-badge", text: "Lait"
      assert_select ".kitchen-line[data-station='bar']", text: /Coca/
      assert_select "form[action=?] input[name='status'][value='preparing']", kitchen_order_transition_path(recente)
    end

    assert_select "#kitchen_order_#{hier.id}", count: 0, message: "les commandes d'hier ne sont pas sur le KDS du jour"
    assert_select "#kitchen_order_#{servie.id}", count: 0, message: "une commande servie sort de la file active"
  end

  test "chaque commande est affichée dans la colonne de son statut" do
    nouvelle = create_order
    en_preparation = create_order
    en_preparation.transition_to!("preparing", actor: "staff")
    prete = create_order
    prete.transition_to!("preparing", actor: "staff")
    prete.transition_to!("ready", actor: "staff")

    sign_in_as
    get kitchen_path

    assert_select "#kitchen_column_received #kitchen_order_#{nouvelle.id}"
    assert_select "#kitchen_column_preparing #kitchen_order_#{en_preparation.id}"
    assert_select "#kitchen_column_ready #kitchen_order_#{prete.id}"
    assert_select "#kitchen_order_#{en_preparation.id} button", text: "Prête"
    assert_select "#kitchen_order_#{prete.id} button", text: "Servie / retirée"
  end

  test "les commandes d'un autre restaurant ne sont jamais affichées" do
    autre = Restaurant.create!(name: "Autre Resto", slug: "autre-kitchen")
    autre_table = autre.tables.create!(label: "Table 1", token: "autre-token")
    commande_autre = create_order(table: autre_table, restaurant: autre)

    sign_in_as
    get kitchen_path

    assert_response :success
    assert_select "#kitchen_order_#{commande_autre.id}", count: 0
  end

  test "la carte expose les liens vers les tickets imprimables de chaque poste du tour" do
    order = create_order
    round = order.order_rounds.first

    sign_in_as
    get kitchen_path

    assert_select "#kitchen_order_#{order.id} a[href=?]", kitchen_ticket_path(round, station: "cuisine"), text: /Cuisine/
    assert_select "#kitchen_order_#{order.id} a[href=?]", kitchen_ticket_path(round, station: "bar"), text: /Bar/
  end

  test "PATCH transition valide received -> preparing met à jour le statut, crée un event staff et enfile le broadcast" do
    order = create_order
    clear_enqueued_jobs

    sign_in_as
    assert_enqueued_jobs 1, only: OrderBroadcastJob do
      patch kitchen_order_transition_path(order), params: { status: "preparing" }
    end

    assert_response :redirect
    assert_redirected_to kitchen_path
    order.reload
    assert_equal "preparing", order.status
    event = order.order_events.sole
    assert_equal "received", event.from_status
    assert_equal "preparing", event.to_status
    assert_equal "staff", event.actor
    assert event.created_at.present?
  end

  test "PATCH cycle preparing -> ready -> served" do
    order = create_order
    order.transition_to!("preparing", actor: "staff")
    clear_enqueued_jobs

    sign_in_as
    patch kitchen_order_transition_path(order), params: { status: "ready" }
    assert_redirected_to kitchen_path
    assert_equal "ready", order.reload.status

    patch kitchen_order_transition_path(order), params: { status: "served" }
    assert_redirected_to kitchen_path
    assert_equal "served", order.reload.status
    assert_equal %w[preparing ready served], order.order_events.reload.map(&:to_status)
  end

  test "PATCH transition invalide répond 422 sans modifier la commande" do
    order = create_order

    sign_in_as
    patch kitchen_order_transition_path(order), params: { status: "ready" }

    assert_response :unprocessable_entity
    assert_equal "received", order.reload.status
    assert_empty order.order_events

    patch kitchen_order_transition_path(order), params: { status: "inconnu" }

    assert_response :unprocessable_entity
    assert_equal "received", order.reload.status
    assert_empty order.order_events
  end

  test "PATCH d'une commande en arrière (ready -> preparing) répond 422" do
    order = create_order
    order.transition_to!("preparing", actor: "staff")
    order.transition_to!("ready", actor: "staff")

    sign_in_as
    patch kitchen_order_transition_path(order), params: { status: "preparing" }

    assert_response :unprocessable_entity
    assert_equal "ready", order.reload.status
    assert_equal 2, order.order_events.count
  end

  test "PATCH valide avec l'Accept de Turbo redirige vers le HTML du board (pas de 200 vide)" do
    order = create_order

    sign_in_as
    patch kitchen_order_transition_path(order), params: { status: "preparing" },
      headers: { "Accept" => "text/vnd.turbo-stream.html, text/html, application/xhtml+xml" }

    assert_response :redirect
    assert_redirected_to kitchen_path
    assert_equal "preparing", order.reload.status
  end

  test "PATCH invalide avec l'Accept de Turbo affiche le board et un message visible en 422" do
    order = create_order

    sign_in_as
    patch kitchen_order_transition_path(order), params: { status: "served" },
      headers: { "Accept" => "text/vnd.turbo-stream.html, text/html, application/xhtml+xml" }

    assert_response :unprocessable_entity
    assert_equal "text/html", response.media_type
    assert_select ".kitchen-alert", text: /Transition invalide/
    assert_select "#kitchen_board #kitchen_order_#{order.id}"
    assert_equal "received", order.reload.status
  end

  test "une commande à emporter (table sans label) affiche À emporter sur le KDS" do
    table_emporter = @restaurant.tables.create!(label: "Emporter temporaire", token: "kitchen-emporter-token")
    table_emporter.update_column(:label, "")
    order = create_order(table: table_emporter)

    sign_in_as
    get kitchen_path

    assert_select "#kitchen_order_#{order.id} .kitchen-table", "À emporter"
  end

  test "PATCH d'une commande d'un autre restaurant répond 404" do
    autre = Restaurant.create!(name: "Autre Resto", slug: "autre-transition")
    autre_table = autre.tables.create!(label: "Table 1", token: "autre-transition-token")
    commande_autre = create_order(table: autre_table, restaurant: autre)

    sign_in_as
    patch kitchen_order_transition_path(commande_autre), params: { status: "preparing" }

    assert_response :not_found
    assert_equal "received", commande_autre.reload.status
  end

  test "la vue cuisine porte le contrôleur de sonnerie et l'audio de nouvelle commande" do
    sign_in_as
    get kitchen_path

    assert_select "main[data-controller='kitchen'][data-kitchen-poll-interval-value='3000']"
    assert_select "audio[data-kitchen-target='audio'][src*='bell']"
    assert_select "turbo-cable-stream-source"
    assert_select "#kitchen_board[data-kitchen-target='board']"
  end
end
