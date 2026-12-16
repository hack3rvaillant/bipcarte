require "components/component_test_case"

module Kitchen
  class OrderCardComponentTest < ComponentTestCase
    setup do
      @restaurant = restaurants(:bipcarte)
      @table = @restaurant.tables.create!(label: "Table 7", token: "component-card-7")
      @category = @restaurant.categories.create!(name: "Kebabs", position: 0)
      @kebab = @restaurant.menu_items.create!(category: @category, name: "Kebab classique", price_cents: 850,
        station: "cuisine", allergens: %w[gluten])
    end

    def create_order_with_rounds(count: 1)
      order = @restaurant.orders.create!(table: @table)
      count.times do |index|
        round = order.order_rounds.create!(round_number: index + 1)
        round.order_items.create!(menu_item: @kebab, name_snapshot: "Kebab classique", unit_price_cents: 850,
          qty: 1, station: "cuisine")
      end
      order
    end

    test "rend la carte avec les data-attributes, l'en-tête et les tours via slots" do
      order = create_order_with_rounds(count: 2)

      render_inline(OrderCardComponent.new(order: order))

      assert_selector "article.kitchen-card#kitchen_order_#{order.id}" \
                      "[data-kitchen-order-id='#{order.id}'][data-order-status='received']"
      assert_selector ".kitchen-ticket-number", text: order.ticket_label
      assert_selector ".kitchen-table", text: "Table 7"
      assert_selector "section.kitchen-round", count: 2
      assert_selector "h3.kitchen-round-title", text: "Tour 1"
      assert_selector "h3.kitchen-round-title", text: "Tour 2"
    end

    test "les tours sont rendus triés par numéro de tour" do
      order = @restaurant.orders.create!(table: @table)
      second = order.order_rounds.create!(round_number: 2)
      first = order.order_rounds.create!(round_number: 1)
      # before_validation :assign_round_number ignore un round_number <= 1 et attribue 3
      # (max + 1) : sans ce update_column, les tours créés sont 2 et 3, pas 2 puis 1.
      first.update_column(:round_number, 1)
      [ second, first ].each do |round|
        round.order_items.create!(menu_item: @kebab, name_snapshot: "Kebab classique", unit_price_cents: 850,
          qty: 1, station: "cuisine")
      end
      order.reload

      render_inline(OrderCardComponent.new(order: order))

      assert_selector "section.kitchen-round", count: 2
      assert_selector "section.kitchen-round", text: /Tour 1/
      assert_selector "section.kitchen-round", text: /Tour 2/
      assert_operator page.text.index("Tour 1"), :<, page.text.index("Tour 2")
    end

    test "statut reçue : bouton de transition vers En préparation" do
      order = create_order_with_rounds
      transition_path = Rails.application.routes.url_helpers.kitchen_order_transition_path(order)

      render_inline(OrderCardComponent.new(order: order))

      assert_selector "footer.kitchen-card-actions form[action='#{transition_path}']" \
                      " input[type='hidden'][name='status'][value='preparing']", visible: :all
      assert_selector "footer.kitchen-card-actions button.kitchen-action-preparing", text: "En préparation"
      assert_no_selector "input[name='status'][value='ready']", visible: :all
    end

    test "statut en préparation : bouton de transition vers Prête" do
      order = create_order_with_rounds
      order.transition_to!("preparing", actor: "staff")

      render_inline(OrderCardComponent.new(order: order))

      assert_selector "button.kitchen-action-ready", text: "Prête"
      assert_selector "input[name='status'][value='ready']", visible: :all
      assert_no_selector "input[name='status'][value='served']", visible: :all
    end

    test "statut prête : bouton de transition vers Servie / retirée" do
      order = create_order_with_rounds
      order.transition_to!("preparing", actor: "staff")
      order.transition_to!("ready", actor: "staff")

      render_inline(OrderCardComponent.new(order: order))

      assert_selector "button.kitchen-action-served", text: "Servie / retirée"
      assert_selector "input[name='status'][value='served']", visible: :all
    end

    test "statut servie : aucun bouton de transition" do
      order = create_order_with_rounds
      order.transition_to!("preparing", actor: "staff")
      order.transition_to!("ready", actor: "staff")
      order.transition_to!("served", actor: "staff")

      render_inline(OrderCardComponent.new(order: order))

      assert_no_selector "footer.kitchen-card-actions button"
      assert_no_selector "footer.kitchen-card-actions form"
    end

    test "porte une bande et un libellé de statut lisibles, l'heure et le temps écoulé" do
      order = create_order_with_rounds
      order.transition_to!("preparing", actor: "staff")

      render_inline(OrderCardComponent.new(order: order))

      assert_selector "article.kitchen-card.kitchen-card--preparing[data-order-status='preparing']"
      assert_selector ".kitchen-status-pill.kitchen-status-pill--preparing", text: "En préparation"
      assert_selector ".kitchen-timing time[datetime='#{order.created_at.iso8601}']",
        text: order.created_at.strftime("%H:%M")
      assert_selector ".kitchen-age[data-created-at='#{order.created_at.iso8601}']", text: /à l'instant|il y a/
    end

    test "le libellé de statut est celui de la commande : Reçue à la création" do
      order = create_order_with_rounds

      render_inline(OrderCardComponent.new(order: order))

      assert_selector ".kitchen-status-pill--received", text: "Reçue"
    end

    test "l'âge de la commande bascule à l'instant, en minutes puis en heures" do
      order = create_order_with_rounds
      order.update_column(:created_at, 7.minutes.ago)

      render_inline(OrderCardComponent.new(order: order))
      assert_selector ".kitchen-age", text: "il y a 7 min"

      order.update_column(:created_at, 2.hours.ago)

      render_inline(OrderCardComponent.new(order: order))
      assert_selector ".kitchen-age", text: "il y a 2 h"
    end

    test "le temps écoulé couvre moins d'une minute et plus d'une heure" do
      order = create_order_with_rounds

      order.update_column(:created_at, 10.seconds.ago)
      render_inline(OrderCardComponent.new(order: order.reload))
      assert_selector ".kitchen-age", text: "à l'instant"

      order.update_column(:created_at, 2.hours.ago)
      render_inline(OrderCardComponent.new(order: order.reload))
      assert_selector ".kitchen-age", text: "il y a 2 h"
    end

    test "affiche le mode de service en vigueur : appel au comptoir par défaut" do
      order = create_order_with_rounds

      render_inline(OrderCardComponent.new(order: order))

      assert_selector ".kitchen-service-mode", text: "Appel au comptoir"
    end

    test "affiche le mode de service en vigueur : service à table" do
      @restaurant.update!(service_mode: "service_table")
      order = create_order_with_rounds

      render_inline(OrderCardComponent.new(order: order))

      assert_selector ".kitchen-service-mode", text: "Service à table"
      assert_no_selector ".kitchen-service-mode", text: "Appel au comptoir"
    end

    test "le mode affiché suit la bascule même pour une commande déjà passée" do
      order = create_order_with_rounds
      order.transition_to!("preparing", actor: "staff")
      render_inline(OrderCardComponent.new(order: order))
      assert_selector ".kitchen-service-mode", text: "Appel au comptoir"

      @restaurant.update!(service_mode: "service_table")
      render_inline(OrderCardComponent.new(order: order.reload))

      assert_selector ".kitchen-service-mode", text: "Service à table"
    end
  end
end
