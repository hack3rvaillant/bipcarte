require "components/component_test_case"

module Ui
  class ModalComponentTest < ComponentTestCase
    test "modale avec titre et description" do
      render_inline(ModalComponent.new(id: "confirm-1", title: "Retirer ce plat ?", description: "Le plat sera retiré."))

      assert_selector "dialog#confirm-1.bip-modal.fixed.max-w-lg"
      assert_selector "h2", text: "Retirer ce plat ?"
      assert_selector "p", text: "Le plat sera retiré."
      assert_selector "button[type='submit'][aria-label='Fermer']"
    end

    test "taille sm, inline, ouvert et contenu en bloc" do
      render_inline(ModalComponent.new(id: "m", size: :sm, inline: true, open: true, classes: "extra")) do
        "Confirmer ?"
      end

      assert_selector "dialog#m.bip-modal--inline.max-w-sm.extra[open]"
      assert_no_selector "dialog.fixed"
      assert_no_selector "dialog.open"
      assert_selector "dialog .mt-4", text: "Confirmer ?"
    end

    test "sans open n'expose pas l'attribut open" do
      render_inline(ModalComponent.new(id: "modal-1", title: "Confirmer"))

      assert_selector "dialog#modal-1"
      assert_no_selector "dialog[open]"
    end
  end
end
