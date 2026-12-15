require "components/component_test_case"

module Kitchen
  class OrderRoundComponentTest < ComponentTestCase
    setup do
      @restaurant = restaurants(:bipcarte)
      @table = @restaurant.tables.create!(label: "Table 7", token: "component-round-7")
      @category = @restaurant.categories.create!(name: "Kebabs", position: 0)
      @kebab = @restaurant.menu_items.create!(category: @category, name: "Kebab classique", price_cents: 850,
        station: "cuisine", allergens: %w[gluten lait])
      @coca = @restaurant.menu_items.create!(category: @category, name: "Coca", price_cents: 250, station: "bar")
      @order = @restaurant.orders.create!(table: @table)
      @round = @order.order_rounds.create!(round_number: 1)
    end

    test "rend un tour avec ses lignes, options, note, allergènes et liens ticket par poste" do
      @round.order_items.create!(menu_item: @kebab, name_snapshot: "Kebab classique", unit_price_cents: 850, qty: 2,
        station: "cuisine", note: "Sans oignons",
        options_snapshot: [
          { "group_name" => "Taille", "name" => "XXL", "price_delta_cents" => 250 },
          { "name" => "Sauce blanche", "price_delta_cents" => 0 }
        ])
      @round.order_items.create!(menu_item: @coca, name_snapshot: "Coca", unit_price_cents: 250, qty: 1,
        station: "bar")

      render_inline(OrderRoundComponent.new(round: @round))

      assert_selector "section.kitchen-round[data-round-id='#{@round.id}']"
      assert_selector "h3.kitchen-round-title", text: "Tour 1"
      assert_selector "li.kitchen-line[data-station='cuisine'] .kitchen-qty", text: "2 ×"
      assert_selector "li.kitchen-line[data-station='cuisine'] .kitchen-line-name", text: "Kebab classique"
      assert_selector "li.kitchen-line[data-station='cuisine'] .station-badge", text: "Cuisine"
      assert_selector "li.kitchen-line[data-station='cuisine'] .kitchen-option", text: /Taille : XXL/
      assert_selector "li.kitchen-line[data-station='cuisine'] .kitchen-option", text: /Sauce blanche/
      assert_selector "li.kitchen-line[data-station='cuisine'] .option-delta", text: "+2,50 €"
      assert_selector "li.kitchen-line[data-station='cuisine'] .kitchen-note", text: "Note : Sans oignons"
      assert_selector "li.kitchen-line[data-station='cuisine'] .allergen-badge", text: "Gluten"
      assert_selector "li.kitchen-line[data-station='cuisine'] .allergen-badge", text: "Lait"
      assert_selector "li.kitchen-line[data-station='bar'] .kitchen-line-name", text: "Coca"
      assert_selector "a.ticket-link[target='_blank'][rel='noopener']", text: "Ticket Cuisine"
      assert_selector "a.ticket-link[target='_blank'][rel='noopener']", text: "Ticket Bar"
      assert_selector "a.ticket-link[href='#{Rails.application.routes.url_helpers.kitchen_ticket_path(@round, station: 'cuisine')}']"
    end

    test "mode lecture seule : aucun lien de ticket imprimable" do
      @round.order_items.create!(menu_item: @coca, name_snapshot: "Coca", unit_price_cents: 250, qty: 1,
        station: "bar")

      render_inline(OrderRoundComponent.new(round: @round, read_only: true))

      assert_selector "section.kitchen-round[data-round-id='#{@round.id}']"
      assert_selector "li.kitchen-line[data-station='bar'] .kitchen-line-name", text: "Coca"
      assert_no_selector "a.ticket-link"
    end

    test "sans option, note ni allergène, ne rend ni liste d'options, ni note, ni allergènes" do
      @round.order_items.create!(menu_item: @coca, name_snapshot: "Coca", unit_price_cents: 250, qty: 1,
        station: "bar")

      render_inline(OrderRoundComponent.new(round: @round))

      assert_no_selector ".kitchen-options"
      assert_no_selector ".kitchen-note"
      assert_no_selector ".kitchen-allergens"
      assert_selector "li.kitchen-line[data-station='bar'] .station-badge", text: "Bar"
      assert_selector "a.ticket-link", count: 1
    end
  end
end
