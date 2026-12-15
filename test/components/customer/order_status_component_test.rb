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
  end
end
