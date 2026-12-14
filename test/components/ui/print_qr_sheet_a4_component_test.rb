require "components/component_test_case"

module Ui
  class PrintQrSheetA4ComponentTest < ComponentTestCase
    test "grille 3 colonnes avec une étiquette par table" do
      render_inline(PrintQrSheetA4Component.new(labels: [
        { table: "Table 1", url: "/r/bipcarte/t/abc123" },
        { table: "Table 2", url: "/r/bipcarte/t/def456" }
      ]))

      assert_selector "section.bip-sheet-a4.grid.grid-cols-3"
      assert_selector "article", count: 2
      assert_selector "article p.font-black", text: "Table 1"
      assert_selector "article p", text: "/r/bipcarte/t/abc123"
    end

    test "sans étiquettes, la grille reste vide" do
      render_inline(PrintQrSheetA4Component.new)

      assert_selector "section.bip-sheet-a4"
      assert_no_selector "article"
    end
  end
end
