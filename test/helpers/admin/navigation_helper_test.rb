require "test_helper"

class Admin::NavigationHelperTest < ActionView::TestCase
  include Admin::NavigationHelper

  test "chaque section n'est active que sur ses chemins" do
    controller.request.path = "/admin"
    assert admin_nav_active?(:dashboard)
    assert_not admin_nav_active?(:menu)
    assert_not admin_nav_active?(:tables)

    controller.request.path = "/admin/categories/new"
    assert admin_nav_active?(:menu)
    assert_not admin_nav_active?(:dashboard)

    controller.request.path = "/admin/tables/print"
    assert admin_nav_active?(:tables)
    assert_not admin_nav_active?(:menu)
  end

  test "une section inconnue n'active aucun onglet" do
    controller.request.path = "/admin"
    assert_not admin_nav_active?(:inconnue)
  end
end
