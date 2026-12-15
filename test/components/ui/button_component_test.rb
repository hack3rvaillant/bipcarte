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

    test "tailles sm, md, lg et icon" do
      render_inline(ButtonComponent.new(label: "Petit", size: :sm))
      assert_selector "button.text-sm"

      render_inline(ButtonComponent.new(label: "Grand", size: :lg))
      assert_selector "button.min-h-13.text-lg"

      render_inline(ButtonComponent.new(label: "↑", size: :icon, aria_label: "Monter"))
      assert_selector "button.size-11.p-0[aria-label='Monter']"
    end

    test "button_classes expose les classes du bouton pour button_to" do
      classes = ButtonComponent.button_classes(variant: :secondary, size: :icon, classes: "extra")

      assert_includes classes, "min-h-11"
      assert_includes classes, "size-11"
      assert_includes classes, "border-border"
      assert_includes classes, "extra"
      assert_includes ButtonComponent.button_classes(variant: :danger), "bg-danger"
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

    test "button_classes expose exactement les classes rendues par le composant" do
      render_inline(ButtonComponent.new(label: "Supprimer", variant: :danger, size: :sm, block: true))
      rendu = Nokogiri::HTML.fragment(rendered_content).at_css("button")["class"].split

      attendu = ButtonComponent.button_classes(variant: :danger, size: :sm, block: true).split

      assert_equal attendu, rendu
      assert_includes attendu, "min-h-11"
      assert_includes attendu, "w-full"
    end

    test "button_classes retombe sur les valeurs par défaut pour variante ou taille inconnue" do
      defaut = ButtonComponent.button_classes(variant: :primary, size: :md)

      assert_equal defaut, ButtonComponent.button_classes(variant: :inconnue, size: :xl)
      assert_equal defaut, ButtonComponent.button_classes(variant: nil, size: nil)
    end

    test "échappe le libellé" do
      render_inline(ButtonComponent.new(label: "<img src=x onerror=alert(1)>"))

      assert_no_selector "img"
      assert_includes rendered_content, "&lt;img src=x onerror=alert(1)&gt;"
    end

    test "form et aria_controls lient un bouton externe à son formulaire et sa zone" do
      render_inline(ButtonComponent.new(label: "Ajouter", type: "submit", form: "draft-form",
                                        aria_controls: "draft-rows"))

      assert_selector "button[type='submit'][form='draft-form'][aria-controls='draft-rows']"
    end
  end
end
