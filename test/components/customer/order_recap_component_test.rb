require "components/component_test_case"

module Customer
  class OrderRecapComponentTest < ComponentTestCase
    setup do
      @restaurant = Restaurant.create!(name: "Kebab du Coin", slug: "recap-resto")
      @table = @restaurant.tables.create!(label: "Table 2")
      @category = @restaurant.categories.create!(name: "Plats")
      @menu_item = @restaurant.menu_items.create!(
        category: @category, name: "Kebab", price_cents: 850, station: "cuisine"
      )
      @order = @restaurant.orders.create!(table: @table)
    end

    test "ne rend rien quand la commande n'a pas encore de plat" do
      render_inline(OrderRecapComponent.new(order: @order))

      refute_selector ".order-recap"
      assert_no_text "Votre commande"
    end

    test "rend une ligne par plat avec quantités, options, note et prix TTC" do
      round = @order.order_rounds.create!
      round.order_items.create!(
        menu_item: @menu_item,
        name_snapshot: "Kebab classique",
        unit_price_cents: 850,
        qty: 2,
        station: "cuisine",
        note: "Sans oignons",
        options_snapshot: [
          { "group_name" => "Taille", "name" => "XXL", "price_delta_cents" => 250 }
        ]
      )

      render_inline(OrderRecapComponent.new(order: @order))

      assert_selector ".order-recap h2", text: "Votre commande"
      assert_selector ".order-recap-line", count: 1
      assert_selector ".order-recap-line", text: /2 ×\s*Kebab classique/
      assert_selector ".order-recap-options", text: "XXL"
      assert_selector ".order-recap-note", text: "Note : Sans oignons"
      assert_selector ".order-recap-price", count: 2
      assert_text "17,00 €"
      assert_selector ".order-recap-total", text: /Total TTC\s*17,00 €/
      refute_selector ".order-round-tag"
    end

    test "affiche un badge de tour et le total dès qu'il y a plusieurs tours" do
      first = @order.order_rounds.create!
      first.order_items.create!(menu_item: @menu_item, name_snapshot: "Kebab classique",
                                unit_price_cents: 850, qty: 1, station: "cuisine")

      second = @order.order_rounds.create!
      second.order_items.create!(menu_item: @menu_item, name_snapshot: "Frites maison",
                                 unit_price_cents: 300, qty: 1, station: "cuisine")

      render_inline(OrderRecapComponent.new(order: @order))

      assert_selector ".order-recap-line", count: 2
      assert_selector ".order-round-tag", count: 2
      assert_text "Tour 1"
      assert_text "Tour 2"
      assert_selector ".order-recap-total", text: /Total TTC\s*11,50 €/
    end
  end
end
