require "components/component_test_case"

module Customer
  class ReadyBannerComponentTest < ComponentTestCase
    setup do
      @restaurant = restaurants(:bipcarte)
      @table = @restaurant.tables.create!(label: "Table 7", token: "component-banner-7")
      @order = @restaurant.orders.create!(table: @table)
    end

    test "rend une bannière plein écran accessible avec le numéro et le rappel de paiement" do
      render_inline(ReadyBannerComponent.new(order: @order))

      assert_selector "section.ready-banner[data-ready-banner][role='alert'][aria-live='assertive']"
      assert_selector ".ready-banner-title", text: "Commande #{@order.ticket_label} prête !"
      assert_selector ".ready-banner-number", text: @order.ticket_label
      assert_selector ".ready-banner-payment", text: /à régler au comptoir/
    end

    test "propose un bouton pour masquer la bannière" do
      render_inline(ReadyBannerComponent.new(order: @order))

      assert_selector "button.ready-banner-dismiss[type='button'][data-action='ready-alert#dismiss']", text: "J'ai compris"
    end

    test "mode comptoir : invite à venir chercher la commande au comptoir, numéro appelé sur l'écran" do
      render_inline(ReadyBannerComponent.new(order: @order))

      assert_selector ".ready-banner-title", text: "Commande #{@order.ticket_label} prête !"
      assert_selector ".ready-banner-message", text: /comptoir.*appelé sur l'écran/i
      assert_selector ".ready-banner-number", text: @order.ticket_label
    end

    test "mode service_table : on vous apporte à table, sans invitation à se déplacer" do
      @restaurant.update!(service_mode: "service_table")
      @order.reload

      render_inline(ReadyBannerComponent.new(order: @order))

      assert_selector ".ready-banner-title", text: "C'est prêt, on vous apporte à table"
      assert_selector ".ready-banner-message", text: /Restez assis, nous vous apportons votre commande à table/
      assert_no_selector ".ready-banner-message", text: /Venez chercher/
      assert_no_selector ".ready-banner-message", text: /appelé sur l'écran/
      assert_selector ".ready-banner-number", text: @order.ticket_label
      assert_selector ".ready-banner-payment", text: /à régler au comptoir/
    end
  end
end
