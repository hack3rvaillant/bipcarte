require "components/component_test_case"

module Ui
  class TableComponentTest < ComponentTestCase
    test "en-têtes, légende et lignes avec première cellule en th" do
      render_inline(TableComponent.new(caption: "Commandes du jour", headers: [ "Numéro", "Table" ],
                                       rows: [ [ "#042", "Table 7" ], [ "#041", "Table 3" ] ]))

      assert_selector "caption.sr-only", text: "Commandes du jour"
      assert_selector "thead th[scope='col']", count: 2
      assert_selector "tbody tr", count: 2
      assert_selector "tbody th[scope='row']", text: "#042"
      assert_selector "tbody td", text: "Table 7"
    end

    test "état vide intégré quand aucune ligne" do
      render_inline(TableComponent.new(headers: [ "Plat", "Prix" ], rows: [],
                                       empty_title: "Aucun plat dans cette catégorie",
                                       empty_text: "Ajoutez un plat depuis l'éditeur de carte.", classes: "mt-2"))

      assert_no_selector "table"
      assert_selector "div.mt-2", text: "Aucun plat dans cette catégorie"
      assert_text "Ajoutez un plat depuis l'éditeur de carte."
    end
  end
end
