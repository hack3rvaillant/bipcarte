require "components/component_test_case"

module Ui
  class TabsComponentTest < ComponentTestCase
    test "onglets actif et inactif avec aria-current" do
      render_inline(TabsComponent.new(label: "Période", items: [
        { label: "Aujourd'hui", href: "/commandes?periode=today", active: true },
        { label: "Hier", href: "/commandes?periode=yesterday" }
      ]))

      assert_selector "nav[aria-label='Période']"
      assert_selector "a[aria-current='page'].bg-bg.text-primary-strong", text: "Aujourd'hui"
      assert_selector "a.text-ink-soft", text: "Hier"
      assert_no_selector "a[aria-current='page']", text: "Hier"
    end

    test "accepte des paires [libellé, href] et la taille sm" do
      render_inline(TabsComponent.new(size: :sm, items: [ [ "Tous", "/postes" ], [ "Grillade", "/postes?station=grill" ] ]))

      assert_selector "a.px-3.text-sm", text: "Tous"
      assert_selector "a[href='/postes?station=grill']", text: "Grillade"
    end
  end
end
