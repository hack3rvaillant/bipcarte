require "components/component_test_case"

module Ui
  class PrintTicketComponentTest < ComponentTestCase
    test "en-tête et lignes avec options et note" do
      render_inline(PrintTicketComponent.new(
        order_number: "042", table_label: "Table 7", round_label: "Tour 1", station: "Grillade",
        lines: [
          { qty: 1, name: "Kebab galette", options: [ "Grande", "Sauce algérienne" ], note: "Sans oignons" },
          { qty: 2, name: "Frites", options: [], note: "" }
        ]
      ))

      assert_selector "article.bip-ticket-80mm"
      assert_selector "header p", text: "#042"
      assert_selector "header p", text: "Table 7 · Tour 1"
      assert_selector "header p", text: "Grillade"
      assert_selector "li", count: 2
      assert_selector "li p", text: "1 × Kebab galette"
      assert_selector "li p", text: "+ Grande"
      assert_selector "li p", text: "+ Sauce algérienne"
      assert_selector "li p.font-bold", text: "NOTE : Sans oignons"
      assert_selector "li p", text: "2 × Frites"
    end

    test "valeurs par défaut sans lignes" do
      render_inline(PrintTicketComponent.new)

      assert_selector "header p", text: "#042"
      assert_no_selector "li"
    end
  end
end
