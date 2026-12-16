require "components/component_test_case"

module Display
  class ReadyOrdersComponentTest < ComponentTestCase
    setup do
      @restaurant = restaurants(:bipcarte)
      @table = @restaurant.tables.create!(label: "Table 7", token: "component-display-7")
    end

    test "liste les numéros prêts en très grand dans une grille" do
      first = @restaurant.orders.create!(table: @table)
      second = @restaurant.orders.create!(table: @table)

      render_inline(ReadyOrdersComponent.new(orders: [ first, second ]))

      assert_selector "ul.display-ready-list.display-ready-grid li.display-ready-order", count: 2
      assert_selector "li.display-ready-order[data-ticket-label='#{first.ticket_label}'] .display-ready-number",
        text: first.ticket_label
      assert_selector "li.display-ready-order[data-ticket-label='#{second.ticket_label}'] .display-ready-number",
        text: second.ticket_label
    end

    test "aucune commande prête : affiche l'état vide élégant" do
      render_inline(ReadyOrdersComponent.new(orders: []))

      assert_selector ".display-empty", text: "Aucune commande prête"
      assert_no_selector "ul.display-ready-list"
      assert_no_selector "li.display-ready-order"
    end

    test "orders vaut par défaut une collection vide" do
      render_inline(ReadyOrdersComponent.new)

      assert_selector ".display-empty", text: "Aucune commande prête"
    end

    test "mode comptoir par défaut : affiche les numéros prêts" do
      first = @restaurant.orders.create!(table: @table)

      render_inline(ReadyOrdersComponent.new(orders: [ first ]))

      assert_selector "li.display-ready-order .display-ready-number", text: first.ticket_label
    end

    test "mode service_table : aucun numéro appelé, message indiquant le service à table" do
      first = @restaurant.orders.create!(table: @table)
      second = @restaurant.orders.create!(table: @table)

      render_inline(ReadyOrdersComponent.new(orders: [ first, second ], service_mode: "service_table"))

      assert_no_selector "li.display-ready-order"
      assert_no_selector ".display-ready-number"
      assert_no_selector "ul.display-ready-list"
      assert_selector ".display-empty.display-service-table",
        text: "Service à table — les commandes sont apportées en salle"
    end
  end
end
