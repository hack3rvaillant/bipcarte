require "test_helper"

class CustomerOrdersControllerTest < ActionDispatch::IntegrationTest
  setup do
    @restaurant = Restaurant.create!(name: "Kebab du Coin", slug: "bipcarte")
    @table = @restaurant.tables.create!(label: "Table 7", token: "table-12-abc123", active: true)
    @order = @restaurant.orders.create!(table: @table)
  end

  test "GET /r/:slug/o/:order_id rend le suivi de commande" do
    get "/r/bipcarte/o/#{@order.id}"

    assert_response :success
    assert_equal "text/html", response.media_type
    assert_select "main[data-slug=?][data-order-id=?]", "bipcarte", @order.id.to_s
    assert_select "h1", "Suivi de commande"
    assert_select "title", /Suivi de commande/
  end

  test "le suivi affiche l'en-tête (numéro, resto, table), les 3 étapes et le paiement comptoir" do
    get "/r/bipcarte/o/#{@order.id}"

    assert_select ".order-tracking-header .order-ticket-label", "#001"
    assert_select ".order-restaurant-name", "Kebab du Coin"
    assert_select ".order-table-label", "Table 7"
    assert_select ".order-status-region[aria-live='polite']"
    assert_select "li.order-step", count: 3
    assert_select "li.order-step--current[aria-current='step'] .order-step-label", "Reçue"
    assert_select ".order-payment-note", /À régler au comptoir/
    assert_select "a.order-add-button[href=?]", "/r/bipcarte/t/table-12-abc123?order_id=#{@order.id}", text: /Ajouter un plat/
    assert_select ".order-skeleton[hidden]"
    assert_select ".order-network-banner[hidden]"
  end

  test "le suivi liste les plats de la commande dans un récapitulatif compact" do
    category = @restaurant.categories.create!(name: "Plats")
    menu_item = @restaurant.menu_items.create!(category: category, name: "Kebab", price_cents: 850, station: "cuisine")
    round = @order.order_rounds.create!
    round.order_items.create!(menu_item: menu_item, name_snapshot: "Kebab classique",
                              unit_price_cents: 850, qty: 1, station: "cuisine")

    get "/r/bipcarte/o/#{@order.id}"

    assert_select ".order-recap h2", "Votre commande"
    assert_select ".order-recap-line", count: 1, text: /Kebab classique/
    assert_select ".order-recap-total", text: /8,50 €/
  end

  test "commande prête : pastille Prête et frise à l'étape courante, sans bannière F19" do
    @order.transition_to!("preparing", actor: "staff")
    @order.transition_to!("ready", actor: "staff")

    get "/r/bipcarte/o/#{@order.id}"

    assert_select "main[data-order-status='ready']"
    assert_select ".order-status--ready", "Prête"
    assert_select "li.order-step--current[data-step='ready'] .order-step-label", "Prête"
    assert_select ".order-ready-banner", count: 0
  end

  test "commande servie : message de fin et retour à la carte, sans bouton Ajouter" do
    %w[preparing ready served].each { |status| @order.transition_to!(status, actor: "staff") }

    get "/r/bipcarte/o/#{@order.id}"

    assert_select "main[data-order-status='served']"
    assert_select ".order-served-message", "Commande servie — merci !"
    assert_select ".order-status--served", "Servie"
    assert_select ".order-back-link", count: 1, text: "Commander autre chose"
    assert_select ".order-payment-note", count: 0
  end

  test "table désactivée : pas de bouton Ajouter" do
    @table.update!(active: false)

    get "/r/bipcarte/o/#{@order.id}"

    assert_response :success
    assert_select ".order-add-button", count: 0
  end

  test "commande introuvable : page 404 avec retour à l'accueil en action primaire" do
    get "/r/bipcarte/o/999999"

    assert_response :not_found
    assert_select "h1", "Commande introuvable"
    assert_select "a.order-retry-button.order-retry-button--primary", text: "Retour à l'accueil"
    assert_select "a.order-secondary-link", text: "Réessayer"
  end

  test "GET /r/:slug/o/:order_id/confirmation rend l'écran de confirmation" do
    get "/r/bipcarte/o/#{@order.id}/confirmation"

    assert_response :success
    assert_select ".confirmation-ticket-number", @order.ticket_label
    assert_select ".confirmation-tagline", "Commandez, on vous appelle."
  end

  test "une route de suivi sans identifiant ne correspond à aucune page" do
    get "/r/bipcarte/o"

    assert_response :not_found
  end

  test "une commande d'un autre restaurant n'est pas accessible par le slug d'un autre resto (pas d'IDOR)" do
    autre = Restaurant.create!(name: "Autre", slug: "autre-resto")

    get "/r/#{autre.slug}/o/#{@order.id}"

    assert_response :not_found
  end

  test "POST JSON sur une table inconnue répond 404 avec le message client traduit" do
    post "/r/bipcarte/t/table-inconnue/orders", params: { items: [] }, as: :json

    assert_response :not_found
    assert_equal "Table ou commande introuvable.", response.parsed_body["error"]
  end

  test "le suivi affiche l'en-tête persistant : numéro en grand, resto, table, statut Reçue et paiement comptoir" do
    get "/r/bipcarte/o/#{@order.id}"

    assert_response :success
    assert_select ".order-ticket-label", text: "#001"
    assert_select ".order-restaurant-name", text: "Kebab du Coin"
    assert_select ".order-table-label", text: "Table 7"
    assert_select ".order-status[data-order-status='received']", text: "Reçue"
    assert_select ".order-payment-note", text: /À régler au comptoir/
    assert_select "turbo-cable-stream-source"
  end

  test "le suivi reflète les statuts En préparation puis Prête" do
    @order.transition_to!("preparing", actor: "staff")
    get "/r/bipcarte/o/#{@order.id}"
    assert_select ".order-status[data-order-status='preparing']", text: "En préparation"

    @order.transition_to!("ready", actor: "staff")
    get "/r/bipcarte/o/#{@order.id}"
    assert_select ".order-status[data-order-status='ready']", text: "Prête"
  end

  test "le suivi se rafraîchit seul en ≤ 5 s (polling) et survit au rechargement" do
    get "/r/bipcarte/o/#{@order.id}"
    first_body = response.body

    assert_response :success
    assert_select "[data-controller='status-poll'][data-status-poll-url-value=?]", "/r/bipcarte/o/#{@order.id}" do |elements|
      interval = elements.sole["data-status-poll-interval-value"].to_i
      assert_operator interval, :>, 0
      assert_operator interval, :<=, 5000
    end
    assert_select "noscript meta[http-equiv='refresh'][content='5']"

    get "/r/bipcarte/o/#{@order.id}"
    assert_equal first_body, response.body

    @order.transition_to!("preparing", actor: "staff")
    get "/r/bipcarte/o/#{@order.id}"
    assert_select ".order-status", text: "En préparation"
  end

  test "une rafale de rechargements/polling du suivi ne crée aucune écriture en base" do
    assert_no_difference [ "Order.count", "OrderRound.count", "OrderItem.count", "OrderEvent.count" ] do
      10.times { get "/r/bipcarte/o/#{@order.id}" }
    end
  end

  test "le suivi affiche le bouton Ajouter vers la carte de la table en mode ajout" do
    get "/r/bipcarte/o/#{@order.id}"

    assert_select "a.order-add-button[href=?]", "/r/bipcarte/t/table-12-abc123?order_id=#{@order.id}", text: /Ajouter un plat/
  end

  test "le suivi affiche les tours et leurs lignes, y compris Tour 2" do
    category = @restaurant.categories.create!(name: "Kebabs")
    kebab = @restaurant.menu_items.create!(category: category, name: "Kebab", price_cents: 850)
    round1 = @order.order_rounds.create!
    round1.order_items.create!(menu_item: kebab, name_snapshot: "Kebab", unit_price_cents: 850, qty: 1, station: "cuisine")
    round2 = @order.order_rounds.create!
    round2.order_items.create!(menu_item: kebab, name_snapshot: "Eau minérale", unit_price_cents: 200, qty: 2,
      station: "bar")

    get "/r/bipcarte/o/#{@order.id}"

    assert_select ".order-round[data-round-number='1'] .order-round-title", text: "Tour 1"
    assert_select ".order-round[data-round-number='1'] .order-line-name", text: "Kebab"
    assert_select ".order-round[data-round-number='2'] .order-round-title", text: "Tour 2"
    assert_select ".order-round[data-round-number='2'] .order-line-name", text: "Eau minérale"
  end

  test "une commande servie affiche Servie / merci et sort de la file active (plus de polling ni d'ajout)" do
    @order.transition_to!("preparing", actor: "staff")
    @order.transition_to!("ready", actor: "staff")
    @order.transition_to!("served", actor: "staff")

    get "/r/bipcarte/o/#{@order.id}"

    assert_response :success
    assert_select ".order-status[data-order-status='served']", text: "Servie"
    assert_select ".order-served-message", text: /merci/i, count: 1
    assert_select "[data-controller='status-poll']", count: 0
    assert_select "a.order-add-button", count: 0
  end

  test "confirmation en mode service_table : on vous apporte à table, paiement au comptoir inchangé" do
    @restaurant.update!(service_mode: "service_table")

    get "/r/bipcarte/o/#{@order.id}/confirmation"

    assert_response :success
    assert_select ".confirmation-tagline", "Commandez, on vous apporte à table."
    assert_select ".confirmation-payment-note", /à régler au comptoir/
  end

  test "carte client en mode service_table : mention d'appel adaptée" do
    @restaurant.update!(service_mode: "service_table")

    get "/r/bipcarte/t/#{@table.token}"

    assert_response :success
    assert_select ".menu-brand-motto", "Commandez, on vous apporte à table."
    assert_select ".cart-payment-note", "À régler au comptoir"
  end

  test "bascule à tout moment : une commande en cours suit le mode courant au moment où elle est prête" do
    restaurant = @restaurant
    restaurant.update!(service_mode: "comptoir")
    @order.transition_to!("preparing", actor: "staff")

    restaurant.update!(service_mode: "service_table")
    @order.transition_to!("ready", actor: "staff")

    get "/r/bipcarte/o/#{@order.id}"

    assert_response :success
    assert_select ".ready-banner-title", "C'est prêt, on vous apporte à table"
    assert_select ".ready-banner-message--comptoir", count: 0
  end

  test "bascule à tout moment : une commande déjà prête adapte son suivi au nouveau mode" do
    restaurant = @restaurant
    restaurant.update!(service_mode: "comptoir")
    @order.transition_to!("preparing", actor: "staff")
    @order.transition_to!("ready", actor: "staff")

    get "/r/bipcarte/o/#{@order.id}"
    assert_select ".ready-banner-title", "Commande #{@order.ticket_label} prête !"

    restaurant.update!(service_mode: "service_table")
    get "/r/bipcarte/o/#{@order.id}"

    assert_select ".ready-banner-title", "C'est prêt, on vous apporte à table"
    assert_select ".order-ticket-label", @order.ticket_label
  end
end
