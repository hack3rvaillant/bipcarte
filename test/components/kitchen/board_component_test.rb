require "components/component_test_case"

module Kitchen
  class BoardComponentTest < ComponentTestCase
    setup do
      @restaurant = restaurants(:bipcarte)
      @table = @restaurant.tables.create!(label: "Table 7", token: "component-board-7")
      @category = @restaurant.categories.create!(name: "Kebabs", position: 0)
      @kebab = @restaurant.menu_items.create!(category: @category, name: "Kebab classique", price_cents: 850,
        station: "cuisine")
    end

    def create_order
      order = @restaurant.orders.create!(table: @table)
      round = order.order_rounds.create!
      round.order_items.create!(menu_item: @kebab, name_snapshot: "Kebab classique", unit_price_cents: 850,
        qty: 1, station: "cuisine")
      order
    end

    test "rend les trois colonnes dans l'ordre avec titres et compteurs" do
      received = create_order
      preparing = create_order
      preparing.transition_to!("preparing", actor: "staff")
      ready = create_order
      ready.transition_to!("preparing", actor: "staff")
      ready.transition_to!("ready", actor: "staff")

      render_inline(BoardComponent.new(orders: [ received, preparing, ready ]))

      assert_selector "section.kitchen-column#kitchen_column_received[data-status='received']"
      assert_selector "section.kitchen-column#kitchen_column_preparing[data-status='preparing']"
      assert_selector "section.kitchen-column#kitchen_column_ready[data-status='ready']"
      assert_selector "#kitchen_column_received h2.kitchen-column-title", text: /Nouvelles/
      assert_selector "#kitchen_column_preparing h2.kitchen-column-title", text: /En préparation/
      assert_selector "#kitchen_column_ready h2.kitchen-column-title", text: /Prêtes/
      assert_selector "#kitchen_column_received #kitchen_order_#{received.id}"
      assert_selector "#kitchen_column_preparing #kitchen_order_#{preparing.id}"
      assert_selector "#kitchen_column_ready #kitchen_order_#{ready.id}"
      assert_selector "#kitchen_column_received .kitchen-count", text: "1"
    end

    test "colonne vide : affiche un message explicite par colonne et aucun compteur de carte" do
      render_inline(BoardComponent.new(orders: []))

      assert_selector ".kitchen-column", count: 3
      assert_selector "#kitchen_column_received p.kitchen-empty", text: /Aucune nouvelle commande/
      assert_selector "#kitchen_column_preparing p.kitchen-empty", text: /Rien en préparation/
      assert_selector "#kitchen_column_ready p.kitchen-empty", text: /Aucune commande prête/
      assert_no_selector "article.kitchen-card"
    end

    test "les compteurs de colonnes sont annoncés en aria-live" do
      order = create_order

      render_inline(BoardComponent.new(orders: [ order ]))

      assert_selector "#kitchen_column_received .kitchen-count[aria-live='polite'][aria-atomic='true']", text: "1"
      assert_selector "#kitchen_column_preparing .kitchen-count[aria-live='polite']", text: "0"
    end

    test "mode lecture seule : propage aux cartes et tours sans action ni lien ticket" do
      order = create_order
      order.order_rounds.first.order_items.create!(menu_item: @kebab, name_snapshot: "Kebab classique",
        unit_price_cents: 850, qty: 1, station: "bar")

      render_inline(BoardComponent.new(orders: [ order ], read_only: true))

      assert_selector "#kitchen_column_received #kitchen_order_#{order.id}"
      assert_selector ".kitchen-line-name", text: "Kebab classique"
      assert_no_selector "form[action*='transition']"
      assert_no_selector "button.kitchen-action"
      assert_no_selector "a.ticket-link"
    end

    test "plusieurs commandes dans une même colonne sont toutes rendues" do
      first = create_order
      second = create_order

      render_inline(BoardComponent.new(orders: [ first, second ]))

      assert_selector "#kitchen_column_received article.kitchen-card", count: 2
      assert_selector "#kitchen_column_received .kitchen-count", text: "2"
    end
  end
end
