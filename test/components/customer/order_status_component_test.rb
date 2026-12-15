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

    test "affiche les 3 étapes avec libellés et étape courante en aria-current" do
      render_inline(OrderStatusComponent.new(order: @order))

      assert_selector "ol.order-steps[aria-label='Avancement de la commande']"
      assert_selector "li.order-step", count: 3
      assert_selector "li.order-step--current[data-step='received'][aria-current='step']", text: "Reçue"
      assert_selector "li.order-step--upcoming[data-step='preparing']", text: "En préparation"
      assert_selector "li.order-step--upcoming[data-step='ready']", text: "Prête"
      assert_selector "li.order-step--current .order-step-marker", text: "1"
    end

    test "marque les étapes passées comme faites quand la commande est en préparation" do
      @order.transition_to!("preparing", actor: "staff")

      render_inline(OrderStatusComponent.new(order: @order))

      assert_selector "li.order-step--done[data-step='received'] .order-step-marker", text: "✓"
      assert_selector "li.order-step--current[data-step='preparing'][aria-current='step']"
      assert_selector "li.order-step--upcoming[data-step='ready']"
    end

    test "quand la commande est prête, les deux premières étapes sont faites" do
      @order.transition_to!("preparing", actor: "staff")
      @order.transition_to!("ready", actor: "staff")

      render_inline(OrderStatusComponent.new(order: @order))

      assert_selector "li.order-step--done", count: 2
      assert_selector "li.order-step--current[data-step='ready'][aria-current='step']"
      assert_selector "li.order-step--upcoming", count: 0
    end

    test "quand la commande est servie, toutes les étapes sont faites et aucune n'est courante" do
      %w[preparing ready served].each { |status| @order.transition_to!(status, actor: "staff") }

      render_inline(OrderStatusComponent.new(order: @order))

      assert_selector "li.order-step--done", count: 3
      assert_selector "li.order-step--current", count: 0
      assert_selector "li.order-step[aria-current]", count: 0
    end
  end
end
