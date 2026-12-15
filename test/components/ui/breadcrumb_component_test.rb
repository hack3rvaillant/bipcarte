require "components/component_test_case"

module Ui
  class BreadcrumbComponentTest < ComponentTestCase
    test "fil d'Ariane : maillons liés, dernier en page courante" do
      render_inline(BreadcrumbComponent.new(items: [
        { label: "Carte", href: "/admin/menu" },
        { label: "Burger", href: "/admin/menu_items/1/edit" },
        { label: "Options" }
      ]))

      assert_selector "nav[aria-label='Fil d\\'Ariane'] ol li a[href='/admin/menu']", text: "Carte"
      assert_selector "nav ol li a[href='/admin/menu_items/1/edit']", text: "Burger"
      assert_selector "nav ol li span[aria-current='page']", text: "Options"
      assert_no_selector "a", text: "Options"
    end

    test "libellé d'accessibilité personnalisable et échappement" do
      render_inline(BreadcrumbComponent.new(label: "Vous êtes ici", items: [
        { label: "<script>alert(1)</script>", href: "/admin/menu" }
      ]))

      assert_selector "nav[aria-label='Vous êtes ici']"
      assert_no_selector "script"
      assert_includes rendered_content, "&lt;script&gt;alert(1)&lt;/script&gt;"
    end
  end
end
