require "components/component_test_case"

module Admin
  module OptionGroups
    class FormComponentTest < ComponentTestCase
      setup do
        @restaurant = restaurants(:bipcarte)
        @category = @restaurant.categories.create!(name: "Kebabs", position: 0)
        @menu_item = @category.menu_items.create!(restaurant: @restaurant, name: "Kebab", price_cents: 850,
                                                  station: "cuisine")
      end

      test "nouveau groupe : formulaire imbriqué, champs et libellé de création" do
        option_group = @menu_item.option_groups.build(min_sel: 0, max_sel: 1)

        render_inline(FormComponent.new(menu_item: @menu_item, option_group: option_group))

        assert_selector "form[action='/admin/menu/menu_items/#{@menu_item.id}/option_groups'].form"
        assert_selector "input[name='option_group[name]'][required]"
        assert_selector "input[type='checkbox'][name='option_group[required]']"
        assert_selector "label[for='option_group_required']", text: "Obligatoire"
        assert_selector "input[name='option_group[min_sel]'][type='number'][min='0']"
        assert_selector "input[name='option_group[max_sel]'][type='number'][min='0']"
        assert_selector "input[type='submit'][value=\"Créer le groupe d'options\"]"
      end

      test "groupe existant : action de mise à jour, valeur et libellé d'enregistrement" do
        option_group = @menu_item.option_groups.create!(name: "Sauces", position: 0, min_sel: 0, max_sel: 1)

        render_inline(FormComponent.new(menu_item: @menu_item, option_group: option_group))

        assert_selector "form[action='/admin/menu/menu_items/#{@menu_item.id}/option_groups/#{option_group.id}']"
        assert_selector "input[name='option_group[name]'][value='Sauces']"
        assert_selector "input[type='submit'][value='Enregistrer']"
      end

      test "groupe invalide : affiche le bandeau d'erreur spécifique" do
        option_group = @menu_item.option_groups.build(name: "", min_sel: 2, max_sel: 1)
        option_group.valid?

        render_inline(FormComponent.new(menu_item: @menu_item, option_group: option_group))

        assert_selector ".bip-form-errors[role='alert']"
        assert_selector ".bip-form-errors p", text: "Le groupe d'options n'a pas pu être enregistré :"
        assert_selector ".bip-form-errors ul li", text: /Nom doit être rempli/
        assert_selector ".bip-form-errors ul li", text: /Choix maximum doit être supérieur ou égal à min_sel/
      end
    end
  end
end
