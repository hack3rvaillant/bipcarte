require "components/component_test_case"

module Admin
  class TesterTableCardComponentTest < ComponentTestCase
    test "affiche le libellé, le QR injecté sans échappement et le lien carte client" do
      table = Table.new(id: 42, label: "Table 7", token: "tok")

      render_inline(TesterTableCardComponent.new(
        table: table,
        qr_svg: '<svg viewBox="0 0 10 10"><rect width="10" height="10"/></svg>',
        menu_path: "/r/kebab-admin/t/tok"
      ))

      assert_selector "article.tester-table-card[data-table-id='42']"
      assert_selector "h3", text: "Table 7"
      assert_selector ".tester-table-card__qr svg rect"
      assert_no_match(/&lt;svg/, rendered_content)
      assert_selector "a[href='/r/kebab-admin/t/tok'][target='_blank'][rel='noopener']"
      assert_text "/r/kebab-admin/t/tok"
    end
  end
end
