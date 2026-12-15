require "components/component_test_case"

module Customer
  class OrderStatusComponentTest < ComponentTestCase
    setup do
      @restaurant = restaurants(:bipcarte)
      @table = @restaurant.tables.create!(label: "Table 7", token: "component-status-7")
      @order = @restaurant.orders.create!(table: @table)
    end

    test "rend le libellé et l'attribut data-order-status du statut courant" do
      render_inline(OrderStatusComponent.new(order: @order))

      assert_selector "span.order-status[data-order-status='received']", text: "Reçue"
    end

    test "reflète chaque statut après transition" do
      {
        "preparing" => "En préparation",
        "ready" => "Prête",
        "served" => "Servie"
      }.each do |status, label|
        @order.transition_to!(status, actor: "staff")

        render_inline(OrderStatusComponent.new(order: @order))

        assert_selector "span.order-status[data-order-status='#{status}']", text: label
      end
    end

    test "rend le message servi une seule fois pour une commande servie" do
      @order.transition_to!("preparing", actor: "staff")
      @order.transition_to!("ready", actor: "staff")
      @order.transition_to!("served", actor: "staff")

      render_inline(OrderStatusComponent.new(order: @order))

      assert_selector ".order-served-message", text: /merci/i, count: 1
    end

    test "n'affiche aucun message servi pour une commande active" do
      render_inline(OrderStatusComponent.new(order: @order))

      assert_no_selector ".order-served-message"
    end
  end
end
