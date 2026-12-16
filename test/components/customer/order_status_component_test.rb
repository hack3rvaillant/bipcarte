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

    test "le libellé de statut et le message servi viennent des clés i18n fr-FR" do
      @order.transition_to!("preparing", actor: "staff")
      @order.transition_to!("ready", actor: "staff")
      @order.transition_to!("served", actor: "staff")

      render_inline(OrderStatusComponent.new(order: @order))

      assert_selector "span.order-status[data-order-status='served']",
                      text: I18n.t("bipcarte.orders.statuses.served")
      assert_selector ".order-served-message",
                      text: I18n.t("bipcarte.orders.status_component.served_message")
    end

    test "les libellés de la frise des 3 étapes viennent des clés i18n fr-FR" do
      render_inline(OrderStatusComponent.new(order: @order))

      assert_selector "ol.order-steps[aria-label='#{I18n.t("bipcarte.orders.status_component.steps_label")}']"
      assert_selector "li.order-step[data-step='received'] .order-step-label",
                      text: I18n.t("bipcarte.orders.statuses.received")
      assert_selector "li.order-step[data-step='preparing'] .order-step-label",
                      text: I18n.t("bipcarte.orders.statuses.preparing")
      assert_selector "li.order-step[data-step='ready'] .order-step-label",
                      text: I18n.t("bipcarte.orders.statuses.ready")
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

    test "verrouille step_state et step_marker pour chacun des 4 statuts" do
      expectations = {
        "received" => { states: %w[current upcoming upcoming], markers: %w[1 2 3] },
        "preparing" => { states: %w[done current upcoming], markers: %w[✓ 2 3] },
        "ready" => { states: %w[done done current], markers: %w[✓ ✓ 3] },
        "served" => { states: %w[done done done], markers: %w[✓ ✓ ✓] }
      }

      transitions = {
        "received" => [],
        "preparing" => %w[preparing],
        "ready" => %w[preparing ready],
        "served" => %w[preparing ready served]
      }

      expectations.each do |status, expected|
        order = @restaurant.orders.create!(table: @table)
        transitions[status].each { |s| order.transition_to!(s, actor: "staff") }

        component = OrderStatusComponent.new(order: order)
        OrderStatusComponent::STEPS.each_with_index do |step, index|
          assert_equal expected[:states][index], component.step_state(step[:status]),
                       "step_state #{step[:status]} pour #{status}"
          assert_equal expected[:markers][index], component.step_marker(step[:status]),
                       "step_marker #{step[:status]} pour #{status}"
        end
      end
    end

    test "quand la commande est servie, toutes les étapes sont faites et aucune n'est courante" do
      %w[preparing ready served].each { |status| @order.transition_to!(status, actor: "staff") }

      render_inline(OrderStatusComponent.new(order: @order))

      assert_selector "li.order-step--done", count: 3
      assert_selector "li.order-step--current", count: 0
      assert_selector "li.order-step[aria-current]", count: 0
    end

    test "expose le numéro de tour courant pour l'état d'alerte par tour" do
      @order.order_rounds.create!
      render_inline(OrderStatusComponent.new(order: @order))
      assert_selector "[data-ready-alert-round='1']"

      @order.order_rounds.create!
      render_inline(OrderStatusComponent.new(order: @order.reload))
      assert_selector "[data-ready-alert-round='2']"
    end

    test "affiche la bannière plein écran quand la commande est prête" do
      @order.transition_to!("preparing", actor: "staff")
      @order.transition_to!("ready", actor: "staff")

      render_inline(OrderStatusComponent.new(order: @order))

      assert_selector "[data-ready-banner][role='alert']"
      assert_selector ".ready-banner-title", text: "Commande #{@order.ticket_label} prête !"
      assert_selector ".ready-banner-number", text: @order.ticket_label
      assert_selector ".ready-banner-payment", text: /à régler au comptoir/
    end

    test "n'affiche pas la bannière pour une commande reçue, en préparation ou servie" do
      render_inline(OrderStatusComponent.new(order: @order))
      assert_no_selector "[data-ready-banner]"

      @order.transition_to!("preparing", actor: "staff")
      render_inline(OrderStatusComponent.new(order: @order))
      assert_no_selector "[data-ready-banner]"

      @order.transition_to!("ready", actor: "staff")
      @order.transition_to!("served", actor: "staff")
      render_inline(OrderStatusComponent.new(order: @order))
      assert_no_selector "[data-ready-banner]"
    end

    test "la bannière prête suit le mode de service courant du restaurant, pas un snapshot de la commande" do
      @order.transition_to!("preparing", actor: "staff")
      @order.transition_to!("ready", actor: "staff")

      render_inline(OrderStatusComponent.new(order: @order))
      assert_selector ".ready-banner-title", text: "Commande #{@order.ticket_label} prête !"

      @restaurant.update!(service_mode: "service_table")

      render_inline(OrderStatusComponent.new(order: @order.reload))
      assert_selector ".ready-banner-title", text: "C'est prêt, on vous apporte à table"

      @restaurant.update!(service_mode: "comptoir")

      render_inline(OrderStatusComponent.new(order: @order.reload))
      assert_selector ".ready-banner-title", text: "Commande #{@order.ticket_label} prête !"
    end
  end
end
