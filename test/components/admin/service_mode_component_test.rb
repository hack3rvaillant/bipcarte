require "components/component_test_case"

module Admin
  class ServiceModeComponentTest < ComponentTestCase
    setup do
      @restaurant = restaurants(:bipcarte)
      @restaurant.update!(service_mode: "comptoir")
    end

    test "propose les deux modes exclusifs avec des libellés clairs et coche le mode courant" do
      render_inline(ServiceModeComponent.new(restaurant: @restaurant, action_url: "/admin/service_mode"))

      assert_selector "form[action='/admin/service_mode'] input[name='_method'][value='patch']", visible: :all
      assert_selector "input[type='radio'][name='service_mode'][value='comptoir'][checked]", visible: :all
      assert_selector "input[type='radio'][name='service_mode'][value='service_table']", visible: :all
      assert_no_selector "input[type='radio'][name='service_mode'][value='service_table'][checked]", visible: :all
      assert_selector "label", text: "Enlèvement au comptoir"
      assert_selector "label", text: "Service à table"
    end

    test "coche service_table quand le restaurant est en service à table" do
      @restaurant.update!(service_mode: "service_table")

      render_inline(ServiceModeComponent.new(restaurant: @restaurant, action_url: "/admin/service_mode"))

      assert_selector "input[type='radio'][name='service_mode'][value='service_table'][checked]", visible: :all
      assert_no_selector "input[type='radio'][name='service_mode'][value='comptoir'][checked]", visible: :all
    end

    test "indique que la bascule s'applique immédiatement, y compris aux commandes en cours" do
      render_inline(ServiceModeComponent.new(restaurant: @restaurant, action_url: "/admin/service_mode"))

      assert_selector ".service-mode-notice", text: /immédiatement.*commandes en cours/
      assert_selector "button[type='submit']", text: "Enregistrer le mode"
    end
  end
end
