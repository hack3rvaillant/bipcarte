require "components/component_test_case"

module Ui
  class ButtonComponentTest < ComponentTestCase
    test "primary rend un bouton avec le libellé" do
      render_inline(ButtonComponent.new(label: "Commander"))

      assert_selector "button[type='button'].bg-primary", text: "Commander"
    end

    test "variantes secondary, ghost et danger" do
      render_inline(ButtonComponent.new(label: "Annuler", variant: :secondary))
      assert_selector "button.bg-bg.border.border-border"

      render_inline(ButtonComponent.new(label: "Retour", variant: :ghost))
      assert_selector "button.bg-transparent.text-primary"

      render_inline(ButtonComponent.new(label: "Supprimer", variant: :danger))
      assert_selector "button.bg-danger.text-white"

      render_inline(ButtonComponent.new(label: "Supprimer", variant: :danger_ghost))
      assert_selector "button.bg-transparent.text-danger.border"
    end

    test "tailles sm, md et lg" do
      render_inline(ButtonComponent.new(label: "Petit", size: :sm))
      assert_selector "button.text-sm"

      render_inline(ButtonComponent.new(label: "Grand", size: :lg))
      assert_selector "button.min-h-13.text-lg"
    end

    test "disabled pose l'attribut disabled et aria-disabled" do
      render_inline(ButtonComponent.new(label: "Désactivé", disabled: true))

      assert_selector "button[disabled][aria-disabled='true']"
    end

    test "loading désactive le bouton et affiche un spinner" do
      render_inline(ButtonComponent.new(label: "Envoi…", loading: true))

      assert_selector "button[disabled][aria-busy='true']"
      assert_selector "button [role='status'] svg.animate-spin"
    end

    test "href rend un lien quand le bouton est actif" do
      render_inline(ButtonComponent.new(label: "Voir la carte", href: "/carte", variant: :secondary))

      assert_selector "a[href='/carte'].bg-bg", text: "Voir la carte"
      assert_no_selector "button"
    end

    test "href inactif rend un bouton désactivé au lieu d'un lien" do
      render_inline(ButtonComponent.new(label: "Voir", href: "/carte", disabled: true))

      assert_no_selector "a"
      assert_selector "button[disabled]"
    end

    test "block, id, data, aria_label et classes supplémentaires" do
      render_inline(ButtonComponent.new(label: "Valider", block: true, id: "submit-order",
                                        data: { turbo_submits_with: "Envoi…" }, aria_label: "Valider la commande",
                                        classes: "mt-4"))

      assert_selector "button#submit-order.w-full.mt-4[data-turbo-submits-with='Envoi…'][aria-label='Valider la commande']"
    end

    test "button_classes expose les mêmes classes que le rendu pour un button_to" do
      classes = ButtonComponent.button_classes(variant: :danger, size: :sm, block: true)

      assert_includes classes, "min-h-11"
      assert_includes classes, "bg-danger"
      assert_includes classes, "text-sm"
      assert_includes classes, "w-full"
    end

    test "échappe le libellé" do
      render_inline(ButtonComponent.new(label: "<img src=x onerror=alert(1)>"))

      assert_no_selector "img"
      assert_includes rendered_content, "&lt;img src=x onerror=alert(1)&gt;"
    end
  end
end
