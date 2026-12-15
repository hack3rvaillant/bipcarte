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
end
