require "test_helper"

class DisplayControllerTest < ActionDispatch::IntegrationTest
  setup do
    @restaurant = restaurants(:bipcarte)
    @table = @restaurant.tables.create!(label: "Table 7", token: "display-token-7")
  end

  test "GET /display rend l'écran d'appel public sans session" do
    get "/display"

    assert_response :success
    assert_equal "text/html", response.media_type
    assert_select "h1", "Commandes prêtes"
    assert_select "title", /Commandes prêtes/
    assert_select ".display-restaurant-name", text: @restaurant.name
  end

  test "l'écran /display est en lecture seule : aucun contrôle staff" do
    ready_order
    get "/display"

    assert_select "main form", count: 0
    assert_select "main button", count: 0
    assert_select "main input", count: 0
    assert_select "main a", count: 0
  end

  test "affiche uniquement les commandes prêtes du jour, au format #NNN" do
    recue = @restaurant.orders.create!(table: @table)
    en_preparation = @restaurant.orders.create!(table: @table)
    en_preparation.transition_to!("preparing", actor: "staff")
    prete = ready_order
    servie = ready_order
    servie.transition_to!("served", actor: "staff")
    hier = @restaurant.orders.create!(table: @table, ticket_date: Date.yesterday, ticket_number: 99)
    hier.transition_to!("preparing", actor: "staff")
    hier.transition_to!("ready", actor: "staff")

    get "/display"

    assert_select "#display_ready_orders .display-ready-order", count: 1
    assert_select "#display_ready_orders .display-ready-order[data-ticket-label='#{prete.ticket_label}']",
      text: prete.ticket_label
    [ recue, en_preparation, servie, hier ].each do |order|
      assert_no_match(/#{format('%03d', order.ticket_number)}/, css_select("#display_ready_orders").text)
    end
    assert_no_match(/Aucune commande prête/, css_select("#display_ready_orders").text)
  end

  test "affiche un état vide élégant avec le nom du restaurant" do
    get "/display"

    assert_select "#display_ready_orders .display-empty", text: /Aucune commande prête/
    assert_select ".display-restaurant-name", text: @restaurant.name
  end

  test "le numéro disparaît dès que la commande passe servie" do
    order = ready_order
    get "/display"
    assert_select ".display-ready-order", text: order.ticket_label

    order.transition_to!("served", actor: "staff")
    get "/display"

    assert_no_match(/#{Regexp.escape(order.ticket_label)}/, css_select("#display_ready_orders").text)
    assert_select "#display_ready_orders .display-empty", text: /Aucune commande prête/
  end

  test "les commandes prêtes d'un autre restaurant ne fuient pas sur /display" do
    other = Restaurant.create!(name: "Autre Resto", slug: "autre-display")
    other_table = other.tables.create!(label: "Table 1")
    other_ticket = nil
    5.times do |index|
      order = other.orders.create!(table: other_table)
      order.transition_to!("preparing", actor: "staff")
      other_ticket = order if index == 4
    end
    other_ticket.transition_to!("ready", actor: "staff")
    assert_equal "#005", other_ticket.ticket_label

    get "/display"

    assert_no_match(/#005/, css_select("#display_ready_orders").text)
    assert_select "#display_ready_orders .display-empty", text: /Aucune commande prête/
  end

  test "une rafale de polling sur /display ne crée aucune écriture" do
    ready_order
    counts = [ Order.count, OrderEvent.count, OrderRound.count, OrderItem.count ]

    5.times do
      get "/display"
      assert_response :success
    end

    assert_equal counts, [ Order.count, OrderEvent.count, OrderRound.count, OrderItem.count ]
  end

  private
    def ready_order
      order = @restaurant.orders.create!(table: @table)
      order.transition_to!("preparing", actor: "staff")
      order.transition_to!("ready", actor: "staff")
      order
    end

  test "mode comptoir : les numéros prêts sont appelés en grand" do
    @restaurant.update!(service_mode: "comptoir")
    order = ready_order

    get "/display"

    assert_select ".display-ready-order .display-ready-number", text: order.ticket_label
    assert_select ".display-service-table", count: 0
  end

  test "mode service_table : aucun numéro n'est appelé, message service à table" do
    @restaurant.update!(service_mode: "service_table")
    order = ready_order

    get "/display"

    assert_response :success
    assert_select "#display_ready_orders .display-ready-order", count: 0
    assert_no_match(/#{Regexp.escape(order.ticket_label)}/, css_select("#display_ready_orders").text)
    assert_select "#display_ready_orders .display-service-table",
      text: /Service à table — les commandes sont apportées en salle/
  end

  test "bascule à tout moment : repasser en comptoir réaffiche les numéros prêts" do
    @restaurant.update!(service_mode: "service_table")
    order = ready_order
    get "/display"
    assert_select "#display_ready_orders .display-ready-order", count: 0

    @restaurant.update!(service_mode: "comptoir")
    get "/display"

    assert_select ".display-ready-order .display-ready-number", text: order.ticket_label
  end
end
