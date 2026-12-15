require "components/component_test_case"

module Customer
  class ReadyBannerComponentTest < ComponentTestCase
    setup do
      @restaurant = restaurants(:bipcarte)
      @table = @restaurant.tables.create!(label: "Table 7", token: "component-ready-7")
      @order = @restaurant.orders.create!(table: @table)
    end

    test "rend une bannière d'alerte avec le numéro et le bouton de rejet" do
      render_inline(ReadyBannerComponent.new(order: @order))

      assert_selector ".order-ready-banner[role='alert'][aria-live='assertive']"
      assert_selector ".order-ready-banner[data-controller='ready-alert'][data-ready-alert-order-id-value='#{@order.id}']"
      assert_selector ".order-ready-title", text: "C'est prêt !"
      assert_selector ".order-ready-number", text: "#001"
      assert_selector "button.order-ready-dismiss[data-action='ready-alert#dismiss']", text: "J'ai compris"
      assert_selector ".order-ready-pulse[aria-hidden='true']"
    end
  end
end
