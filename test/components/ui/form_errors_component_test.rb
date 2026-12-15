require "components/component_test_case"

module Ui
  class FormErrorsComponentTest < ComponentTestCase
    setup do
      @restaurant = restaurants(:bipcarte)
    end

    test "sans erreur, ne rend rien" do
      category = @restaurant.categories.new(name: "Burgers")
      category.valid?

      render_inline(FormErrorsComponent.new(object: category))

      assert_no_selector ".bip-form-errors"
    end

    test "rend un résumé role=alert focusable avec lien vers le champ en erreur" do
      category = @restaurant.categories.new(name: "")
      category.valid?

      render_inline(FormErrorsComponent.new(object: category))

      assert_selector ".bip-form-errors[role='alert'][tabindex='-1'][data-controller='form-errors']"
      assert_selector ".bip-form-errors__title", text: "Le formulaire contient des erreurs :"
      assert_selector ".bip-form-errors a[href='#category_name']", text: /Le nom est obligatoire/
    end

    test "accepte un titre personnalisé" do
      option_group = OptionGroup.new
      option_group.valid?

      render_inline(FormErrorsComponent.new(object: option_group, title: "Le groupe d'options n'a pas pu être enregistré :"))

      assert_selector ".bip-form-errors__title", text: "Le groupe d'options n'a pas pu être enregistré :"
    end

    test "une erreur de base est affichée sans lien vers un champ" do
      menu_import = MenuImport.new
      menu_import.errors.add(:base, "Erreur générale")

      render_inline(FormErrorsComponent.new(object: menu_import))

      assert_selector ".bip-form-errors li", text: "Erreur générale"
      assert_no_selector ".bip-form-errors a"
    end

    test "les champs imbriqués pointent vers l'id du formulaire du modèle" do
      option = Option.new
      option.valid?

      render_inline(FormErrorsComponent.new(object: option))

      assert_selector ".bip-form-errors a[href='#option_name']"
    end

    test "field_anchors surcharge l'id cible quand l'attribut d'erreur diffère du champ" do
      menu_item = @restaurant.menu_items.new(name: "Plat", price_euros: "abc")
      menu_item.valid?

      render_inline(FormErrorsComponent.new(object: menu_item,
                                            field_anchors: { price_cents: "menu_item_price_euros" }))

      assert_selector ".bip-form-errors a[href='#menu_item_price_euros']"
      assert_no_selector ".bip-form-errors a[href='#menu_item_price_cents']"
    end

    test "field_anchors avec nil supprime le lien vers un champ absent" do
      menu_item = @restaurant.menu_items.new(name: "Plat", price_euros: "5,00")
      menu_item.valid?

      render_inline(FormErrorsComponent.new(object: menu_item,
                                            field_anchors: { category: nil }))

      assert_selector ".bip-form-errors li"
      assert_no_selector ".bip-form-errors a[href='#menu_item_category']"
      assert_no_selector ".bip-form-errors a"
    end
  end
end
