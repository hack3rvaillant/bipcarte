require "components/component_test_case"

module Ui
  class BottomSheetComponentTest < ComponentTestCase
    test "bottom sheet avec titre, sous-titre et poignée" do
      render_inline(BottomSheetComponent.new(id: "options-1", title: "Kebab galette", subtitle: "10,90 €"))

      assert_selector "dialog#options-1.fixed.bottom-sheet"
      assert_selector "h2", text: "Kebab galette"
      assert_selector "p", text: "10,90 €"
      assert_selector "div.h-1\\.5.w-10[aria-hidden='true']"
    end

    test "variante inline ouverte avec contenu en bloc et bouton Fermer" do
      render_inline(BottomSheetComponent.new(id: "sg", inline: true, open: true, classes: "extra")) do
        "Options"
      end

      assert_selector "dialog#sg.bottom-sheet--inline.extra[open]"
      assert_selector "dialog", text: "Options"
      assert_no_selector "h2"
      assert_selector "button[type='submit'][aria-label='Fermer']"
    end

    test "sans open n'expose pas l'attribut open et garde le bouton Fermer sans titre" do
      render_inline(BottomSheetComponent.new(id: "sheet-1"))

      assert_selector "dialog#sheet-1"
      assert_no_selector "dialog[open]"
      assert_no_selector "dialog.open"
      assert_selector "button[aria-label='Fermer']"
    end

    test "id par défaut" do
      render_inline(BottomSheetComponent.new)

      assert_selector "dialog#bottom-sheet"
    end

    test "data, aria et title_tag sont transmis au dialogue" do
      render_inline(BottomSheetComponent.new(id: "item-sheet-7", title: "Kebab classique", title_tag: :h3,
                                             data: { cart_sheet: true, item_id: 7 }, aria: { label: "Kebab classique" }))

      assert_selector "dialog#item-sheet-7[data-cart-sheet='true'][data-item-id='7'][aria-label='Kebab classique']"
      assert_selector "dialog#item-sheet-7 h3", text: "Kebab classique"
    end

    test "title_tag inconnu retombe sur h2" do
      render_inline(BottomSheetComponent.new(id: "s", title: "Panier", title_tag: :script))

      assert_selector "dialog#s h2", text: "Panier"
      assert_no_selector "script"
    end

    test "title_tag nil retombe sur h2 sans erreur" do
      render_inline(BottomSheetComponent.new(id: "s", title: "Panier", title_tag: nil))

      assert_selector "dialog#s h2", text: "Panier"
    end
  end
end
