require "test_helper"

class KitchenTicketsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @restaurant = restaurants(:bipcarte)
    @table = @restaurant.tables.create!(label: "Table 7", token: "ticket-token-7")
    @category = @restaurant.categories.create!(name: "Kebabs", position: 0)
    @kebab = @restaurant.menu_items.create!(category: @category, name: "Kebab classique", price_cents: 850,
      station: "cuisine", allergens: %w[gluten lait])
    @coca = @restaurant.menu_items.create!(category: @category, name: "Coca", price_cents: 250, station: "bar")

    @order = @restaurant.orders.create!(table: @table)
    @round = @order.order_rounds.create!
    @round.order_items.create!(menu_item: @kebab, name_snapshot: "Kebab classique", unit_price_cents: 850, qty: 2,
      station: "cuisine", note: "Sans oignons",
      options_snapshot: [ { "group_name" => "Taille", "name" => "XXL", "price_delta_cents" => 250 } ])
    @round.order_items.create!(menu_item: @coca, name_snapshot: "Coca", unit_price_cents: 250, qty: 1, station: "bar")
  end

  test "GET ticket sans session redirige vers la connexion gérant" do
    get kitchen_ticket_path(@round, station: "cuisine")

    assert_response :redirect
    assert_redirected_to "/admin/login"
  end

  test "le ticket cuisine contient l'en-tête, les mentions et uniquement les lignes cuisine" do
    sign_in_as
    get kitchen_ticket_path(@round, station: "cuisine")

    assert_response :success
    assert_select "main.ticket-sheet[data-station='cuisine']"
    assert_select ".ticket-restaurant", @restaurant.name
    assert_select ".ticket-number", @order.ticket_label
    assert_select ".ticket-table", "Table 7"
    assert_select ".ticket-round", "Tour 1"
    assert_select ".ticket-station", /Cuisine/
    assert_select ".ticket-payment", "À régler au comptoir"
    assert_select ".ticket-line", count: 1
    assert_select ".ticket-line-name", /2 ×\s*Kebab classique/
    assert_select ".ticket-options", text: /XXL/
    assert_select ".ticket-note", text: /Sans oignons/
    assert_select ".allergen-badge", text: "Gluten"
    assert_select ".allergen-badge", text: "Lait"
    assert_no_match(/Coca/, response.body, "le ticket cuisine ne doit pas contenir les lignes du bar")
  end

  test "le ticket bar ne contient que les lignes du bar" do
    sign_in_as
    get kitchen_ticket_path(@round, station: "bar")

    assert_response :success
    assert_select ".ticket-station", /Bar/
    assert_select ".ticket-line", count: 1
    assert_select ".ticket-line-name", /1 ×\s*Coca/
    assert_no_match(/Kebab classique/, response.body)
  end

  test "le ticket d'un tour 2 affiche Tour 2" do
    second_round = @order.order_rounds.create!
    second_round.order_items.create!(menu_item: @coca, name_snapshot: "Coca", unit_price_cents: 250, qty: 1, station: "bar")

    sign_in_as
    get kitchen_ticket_path(second_round, station: "bar")

    assert_response :success
    assert_select ".ticket-round", "Tour 2"
  end

  test "le ticket est rendu sans chrome de navigation" do
    sign_in_as
    get kitchen_ticket_path(@round, station: "cuisine")

    assert_response :success
    assert_select "nav", count: 0
    assert_select ".print-toolbar.no-print"
    assert_select "body.ticket-body"
  end

  test "le ticket d'un poste sans ligne affiche Aucune ligne pour ce poste" do
    commande_bar = @restaurant.orders.create!(table: @table)
    round_bar = commande_bar.order_rounds.create!
    round_bar.order_items.create!(menu_item: @coca, name_snapshot: "Coca", unit_price_cents: 250, qty: 1, station: "bar")

    sign_in_as
    get kitchen_ticket_path(round_bar, station: "cuisine")

    assert_response :success
    assert_select ".ticket-empty", "Aucune ligne pour ce poste."
    assert_select ".ticket-line", count: 0
  end

  test "le ticket d'une commande à emporter affiche À emporter" do
    table_emporter = @restaurant.tables.create!(label: "Emporter temporaire", token: "ticket-emporter-token")
    table_emporter.update_column(:label, "")
    commande = @restaurant.orders.create!(table: table_emporter)
    round = commande.order_rounds.create!
    round.order_items.create!(menu_item: @kebab, name_snapshot: "Kebab classique", unit_price_cents: 850, qty: 1,
      station: "cuisine")

    sign_in_as
    get kitchen_ticket_path(round, station: "cuisine")

    assert_response :success
    assert_select ".ticket-table", "À emporter"
  end

  test "un poste inconnu répond 404" do
    sign_in_as
    get kitchen_ticket_path(@round, station: "dessert")

    assert_response :not_found
  end

  test "le ticket d'une commande d'un autre restaurant répond 404" do
    autre = Restaurant.create!(name: "Autre Resto", slug: "autre-ticket")
    autre_table = autre.tables.create!(label: "Table 1", token: "autre-ticket-token")
    commande_autre = autre.orders.create!(table: autre_table)
    round_autre = commande_autre.order_rounds.create!
    boisson = autre.menu_items.create!(category: autre.categories.create!(name: "Boissons"), name: "Eau",
      price_cents: 200, station: "bar")
    round_autre.order_items.create!(menu_item: boisson, name_snapshot: "Eau", unit_price_cents: 200, qty: 1, station: "bar")

    sign_in_as
    get kitchen_ticket_path(round_autre, station: "bar")

    assert_response :not_found
  end

  test "le ticket 80 mm indique le mode de service en vigueur : appel au comptoir par défaut" do
    sign_in_as
    get kitchen_ticket_path(@round, station: "cuisine")

    assert_response :success
    assert_select ".ticket-service-mode", "Mode : Appel au comptoir"
    assert_select ".ticket-payment", "À régler au comptoir"
  end

  test "le ticket 80 mm indique le service à table quand le mode est basculé, sans régression du contenu" do
    @restaurant.update!(service_mode: "service_table")
    sign_in_as
    get kitchen_ticket_path(@round, station: "cuisine")

    assert_response :success
    assert_select ".ticket-service-mode", "Mode : Service à table"
    assert_select ".ticket-number", @order.ticket_label
    assert_select ".ticket-table", "Table 7"
    assert_select ".ticket-line", count: 1
    assert_select ".allergen-badge", text: "Gluten"
    assert_select ".ticket-payment", "À régler au comptoir"
  end
end
