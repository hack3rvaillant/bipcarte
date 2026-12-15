require "components/component_test_case"

module Ui
  class TextareaComponentTest < ComponentTestCase
    test "label, valeur et lignes" do
      render_inline(TextareaComponent.new(name: "description", label: "Description", value: "Galette.", rows: 4))

      assert_selector "label[for='description']", text: "Description"
      assert_selector "textarea#description[name='description'][rows='4']", text: "Galette."
      assert_selector "textarea.placeholder\\:text-ink-soft"
    end

    test "échappe le contenu saisi" do
      render_inline(TextareaComponent.new(name: "note", label: "Note", value: "<b>sans piment</b>"))

      assert_includes rendered_content, "&lt;b&gt;sans piment&lt;/b&gt;"
      assert_no_selector "textarea b"
    end

    test "hint et erreur reliés par ARIA" do
      render_inline(TextareaComponent.new(name: "note", label: "Note", hint: "140 caractères.", error: "Trop long."))

      assert_selector "textarea[aria-invalid='true'][aria-describedby='note-hint note-error'].border-danger"
      assert_selector "p#note-hint", text: "140 caractères."
      assert_selector "p#note-error", text: "Trop long."
    end

    test "requis, désactivé, placeholder et maxlength" do
      render_inline(TextareaComponent.new(name: "note", label: "Note", required: true, disabled: true,
                                          placeholder: "Sans oignons…", maxlength: 140, classes: "extra"))

      assert_selector "textarea.extra[required][disabled][placeholder='Sans oignons…'][maxlength='140']"
      assert_selector "label span.text-danger", text: "*"
    end

    test "data est transmis au textarea pour brancher Stimulus" do
      render_inline(TextareaComponent.new(name: "note", label: "Note",
                                          data: { cart_note: true, action: "input->cart#updateNoteCounter" }))

      assert_selector "textarea[data-cart-note='true'][data-action='input->cart#updateNoteCounter']"
    end
  end
end
