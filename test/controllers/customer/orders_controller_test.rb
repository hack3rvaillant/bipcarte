require "test_helper"

class CustomerOrdersControllerTest < ActionDispatch::IntegrationTest
  setup do
    @restaurant = Restaurant.create!(name: "Kebab du Coin", slug: "bipcarte")
    @table = @restaurant.tables.create!(label: "Table 7", token: "table-12-abc123", active: true)
    # ticket_number (42) diffère volontairement de l'id technique : la vue doit afficher
    # la référence journalière Order#ticket_label, jamais un padding de l'id.
    @order = @restaurant.orders.create!(table: @table, ticket_number: 42)
  end

  test "GET /r/:slug/o/:order_id rend le suivi de commande" do
    get "/r/bipcarte/o/#{@order.id}"

    assert_response :success
    assert_equal "text/html", response.media_type
    assert_select "main[data-slug=?][data-order-id=?]", "bipcarte", @order.id.to_s
    assert_select "h1", "Suivi de commande"
    assert_select "title", /Suivi de commande/
  end

  test "le suivi affiche l'en-tête collant, le numéro géant, les 3 étapes et la mention comptoir" do
    get "/r/bipcarte/o/#{@order.id}"

    assert_response :success
    assert_select ".bip-tracking-head .bip-order-number", "#042"
    assert_select ".bip-tracking-head .bip-order-number[aria-live='polite']"
    assert_select ".bip-tracking-head .bip-status-pill--received", "Reçue"
    assert_select "ol.bip-steps[aria-label]" do
      assert_select "li.bip-step", count: 3
      assert_select "li.bip-step--current", text: "Reçue"
      assert_select "li.bip-step", text: "En préparation"
      assert_select "li.bip-step", text: "Prête"
    end
    assert_select ".bip-pay-note", text: /comptoir/
    assert_select ".bip-ready-banner[role='alert'][hidden]", text: /C'est prêt/
    assert_select ".bip-btn", text: /Ajouter/
  end

  test "le numéro affiché est ticket_label (pas l'id de la commande)" do
    assert_not_equal @order.id, @order.ticket_number

    get "/r/bipcarte/o/#{@order.id}"

    affiches = css_select(".bip-order-number").map(&:text)
    assert_equal [ @order.ticket_label ], affiches
    assert_not_includes affiches, "##{@order.id.to_s.rjust(3, '0')}"
  end

  test "aucun numéro inventé quand la commande est inconnue ou hors du restaurant du slug" do
    get "/r/bipcarte/o/999999"
    assert_response :success
    assert_select ".bip-order-number", "—"
    assert_no_match(/#999999/, response.body)

    autre = Restaurant.create!(name: "Autre", slug: "autre")
    table_autre = autre.tables.create!(label: "Table 1", token: "token-autre", active: true)
    commande_autre = autre.orders.create!(table: table_autre, ticket_number: 7)

    get "/r/bipcarte/o/#{commande_autre.id}"
    assert_response :success
    assert_select ".bip-order-number", "—"
  end

  test "l'identifiant de commande est transmis à la vue" do
    get "/r/kebab-du-coin/o/9876"

    assert_response :success
    assert_select "main[data-order-id=?]", "9876"
    assert_select "main[data-slug=?]", "kebab-du-coin"
  end

  test "une route de suivi sans identifiant ne correspond à aucune page" do
    get "/r/bipcarte/o"
    assert_response :not_found
  end
end
