require "components/component_test_case"

module Admin
  module Options
    class FormComponentTest < ComponentTestCase
      setup do
        @restaurant = restaurants(:bipcarte)
        @category = @restaurant.categories.create!(name: "Kebabs", position: 0)
        @menu_item = @category.menu_items.create!(restaurant: @restaurant, name: "Kebab", price_cents: 850,
                                                  station: "cuisine")
        @option_group = @menu_item.option_groups.create!(name: "Sauces", position: 0, min_sel: 0, max_sel: 1)
      end

      test "nouvelle option : formulaire imbriqué, champs et libellé d'ajout" do
        option = @option_group.options.build(price_delta_cents: 0)

        render_inline(FormComponent.new(menu_item: @menu_item, option_group: @option_group, option: option))

        assert_selector "form[action='/admin/menu/menu_items/#{@menu_item.id}/option_groups/#{@option_group.id}/options']"
        assert_selector "input[name='option[name]'][required][placeholder='Ex. Cheddar']"
        assert_selector "label[for='option_name']", text: "Nom"
        assert_selector "input[name='option[price_delta_euros]'][inputmode='decimal'][placeholder='0,80']"
        assert_selector "label[for='option_price_delta_euros']", text: "Supplément (€)"
        assert_selector "#option_price_delta_euros-hint",
                        text: "Laissez 0 ou vide si l'option est incluse dans le prix du plat."
        assert_selector "input[type='submit'][value=\"Ajouter l'option\"]"
        assert_selector "a[href='/admin/menu/menu_items/#{@menu_item.id}/option_groups']", text: "Annuler"
      end

      test "option existante : action de mise à jour, valeur et libellé d'enregistrement" do
        option = @option_group.options.create!(name: "Blanche", price_delta_cents: 80, position: 0)

        render_inline(FormComponent.new(menu_item: @menu_item, option_group: @option_group, option: option))

        assert_selector "form[action='/admin/menu/menu_items/#{@menu_item.id}/option_groups/#{@option_group.id}/options/#{option.id}']"
        assert_selector "input[name='option[name]'][value='Blanche']"
        assert_selector "input[name='option[price_delta_euros]'][value='0.80']"
        assert_selector "input[type='submit'][value='Enregistrer']"
      end

      test "option invalide : affiche le bandeau d'erreur spécifique" do
        option = @option_group.options.build(name: "", price_delta_cents: 0)
        option.valid?

        render_inline(FormComponent.new(menu_item: @menu_item, option_group: @option_group, option: option))

        assert_selector ".bip-form-errors[role='alert']"
        assert_selector ".bip-form-errors p", text: "L'option n'a pas pu être enregistrée :"
        assert_selector ".bip-form-errors ul li", text: "Nom doit être rempli"
        assert_selector ".bip-form-errors a[href='#option_name']"
        assert_selector "input#option_name[aria-invalid='true']"
      end
    end
  end
end
