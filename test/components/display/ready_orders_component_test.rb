require "components/component_test_case"

module Display
  class ReadyOrdersComponentTest < ComponentTestCase
    setup do
      @restaurant = restaurants(:bipcarte)
      @table = @restaurant.tables.create!(label: "Table 7", token: "component-display-7")
    end

    test "liste les numéros des commandes prêtes dans une ul" do
      first = @restaurant.orders.create!(table: @table)
      second = @restaurant.orders.create!(table: @table)

      render_inline(ReadyOrdersComponent.new(orders: [ first, second ]))

      assert_selector "ul.display-ready-list li.display-ready-order", count: 2
      assert_selector "li.display-ready-order", text: first.ticket_label
      assert_selector "li.display-ready-order", text: second.ticket_label
    end

    test "aucune commande prête : ne rend rien" do
      render_inline(ReadyOrdersComponent.new(orders: []))

      assert_no_selector "ul.display-ready-list"
      assert_no_selector "li.display-ready-order"
    end

    test "orders vaut par défaut une collection vide" do
      render_inline(ReadyOrdersComponent.new)

      assert_no_selector "ul.display-ready-list"
    end
  end
end
