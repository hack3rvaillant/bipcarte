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
  end
end
