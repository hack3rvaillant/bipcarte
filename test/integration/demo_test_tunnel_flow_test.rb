require "test_helper"

# Recette E2E du tunnel démo T3 (COM-131) : inscription (T1) → injection démo (T2)
# → scan du QR d'une table → commande client (sans login) → la commande arrive dans
# le KDS du bon restaurant avec son numéro de ticket → transitions de statut
# reflétées en base et sur le suivi client → aucune fuite inter-restaurants.
class DemoTestTunnelFlowTest < ActionDispatch::IntegrationTest
  test "inscription, démo, scan QR, commande, cuisine 2e écran et suivi client de bout en bout" do
    post "/inscription", params: { registration: {
      restaurant_name: "Le Comptoir des Halles",
      email_address: "gerant@comptoir-halles.fr",
      password: "password123",
      password_confirmation: "password123"
    } }
    assert_response :see_other
    assert_redirected_to "/admin/onboarding"

    restaurant = Restaurant.find_by!(slug: "le-comptoir-des-halles")

    post "/admin/demo_data"
    assert_response :redirect
    assert_equal 4, restaurant.tables.count

    get "/admin/tester"
    assert_response :success
    table = restaurant.tables.active.order(:label).first
    assert_select "article.tester-table-card[data-table-id='#{table.id}'] svg", count: 1
    assert_select "a[href='#{table.scan_path}']"
    assert_select "a[href='/kitchen'][target='_blank']"

    # Scan du QR : la carte client s'ouvre sans session.
    get table.scan_path
    assert_response :success
    assert_select "h1", "Le Comptoir des Halles"
    assert_select ".table-badge", "Table 1"

    # Commande passée depuis la carte client, sans login.
    item = restaurant.menu_items.find_by!(name: "Coca-Cola 33 cl")
    post "/r/#{restaurant.slug}/t/#{table.token}/orders",
      params: { items: [ { menu_item_id: item.id, qty: 1 } ] }, as: :json
    assert_response :created
    payload = response.parsed_body
    order = Order.find(payload["order_id"])
    assert_equal "#001", payload["ticket_label"]
    assert_equal "received", order.status

    # 2e écran : le gérant ouvre /kitchen dans une session indépendante (autre cookie jar).
    other_screen = open_session
    other_screen.get "/kitchen"
    assert_equal 302, other_screen.response.status
    assert_equal "http://www.example.com/admin/login", other_screen.response.location

    other_screen.post "/admin/login",
      params: { email_address: "gerant@comptoir-halles.fr", password: "password123" }
    assert_equal 302, other_screen.response.status
    assert_equal "http://www.example.com/kitchen", other_screen.response.location

    other_screen.get "/kitchen"
    assert_equal 200, other_screen.response.status
    other_screen.assert_select "#kitchen_order_#{order.id}" do
      other_screen.assert_select ".kitchen-ticket-number", order.ticket_label
      other_screen.assert_select ".kitchen-table", "Table 1"
      other_screen.assert_select ".kitchen-line", text: /Coca-Cola 33 cl/
    end

    # Transitions de statut : preparing → ready, en base et côté suivi client.
    other_screen.patch "/kitchen/orders/#{order.id}/transition", params: { status: "preparing" }
    assert_equal 302, other_screen.response.status
    assert_equal "preparing", order.reload.status

    get payload["tracking_url"]
    assert_response :success
    assert_select "main[data-order-status='preparing']"
    assert_select ".order-status--preparing", "En préparation"

    other_screen.patch "/kitchen/orders/#{order.id}/transition", params: { status: "ready" }
    assert_equal 302, other_screen.response.status
    assert_equal "ready", order.reload.status

    get payload["tracking_url"]
    assert_response :success
    assert_select "main[data-order-status='ready']"
    assert_select ".order-status--ready", "Prête"

    # Isolation : un autre restaurant ne voit ni ne pilote cette commande.
    autre = Restaurant.create!(name: "Autre Restaurant", slug: "autre-restaurant-e2e")
    User.create!(email_address: "autre-e2e@example.com", password: "password123",
      password_confirmation: "password123", restaurant: autre)
    delete "/admin/logout"
    post "/admin/login", params: { email_address: "autre-e2e@example.com", password: "password123" }
    assert_response :redirect

    get "/kitchen"
    assert_response :success
    assert_select "#kitchen_order_#{order.id}", count: 0
    assert_select "#kitchen_board .kitchen-card", count: 0

    patch "/kitchen/orders/#{order.id}/transition", params: { status: "served" }
    assert_response :not_found
    assert_equal "ready", order.reload.status

    get "/r/#{autre.slug}/o/#{order.id}"
    assert_response :not_found

    get "/admin/tester"
    assert_response :success
    assert_select "article.tester-table-card", count: 0
    assert_no_match(/Le Comptoir des Halles/, response.body)
  end
end
