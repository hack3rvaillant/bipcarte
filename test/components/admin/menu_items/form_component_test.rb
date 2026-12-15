require "components/component_test_case"

module Admin
  module MenuItems
    class FormComponentTest < ComponentTestCase
      setup do
        @restaurant = restaurants(:bipcarte)
        @category = @restaurant.categories.create!(name: "Kebabs", position: 0)
      end

      test "nouveau plat : tous les champs, champs de saisie et libellé de création" do
        menu_item = @category.menu_items.build(restaurant: @restaurant)

        render_inline(FormComponent.new(menu_item: menu_item))

        assert_selector "form[action='/admin/menu_items'][enctype='multipart/form-data']"
        assert_selector "input[type='hidden'][name='menu_item[category_id]'][value='#{@category.id}']", visible: :all
        assert_selector "input[name='menu_item[name]'][required]"
        assert_selector "textarea[name='menu_item[description]'][rows='3']"
        assert_selector "input[name='menu_item[price_euros]'][inputmode='decimal'][required]"
        assert_selector "input[name='menu_item[kcal]'][type='number'][min='0']"
        assert_selector "input[name='menu_item[photo]'][type='file'][accept='image/jpeg,image/png,image/webp']"
        assert_selector "p", text: "JPG, PNG ou WEBP — 5 Mo maximum."
        assert_selector "input[type='checkbox'][name='menu_item[available]']"
        assert_selector "label[for='menu_item_available']", text: "Disponible à la vente"
        assert_selector "fieldset legend", text: "Poste"
        MenuItem::STATIONS.each do |station|
          assert_selector "input[type='radio'][name='menu_item[station]'][value='#{station}']#menu_item_station_#{station}"
        end
        assert_selector "fieldset legend", text: "Labels"
        assert_selector "input[type='checkbox'][name='menu_item[labels][]'][value='vegan']"
        assert_selector "fieldset legend", text: "Allergènes"
        assert_selector "input[type='checkbox'][name='menu_item[allergens][]'][value='gluten']"
        assert_selector "input[type='submit'][value='Créer le plat']"
      end

      test "plat existant : action de mise à jour, sans champ caché de catégorie, libellé d'enregistrement" do
        menu_item = @category.menu_items.create!(restaurant: @restaurant, name: "Kebab", price_cents: 850,
                                                 station: "cuisine", available: true)

        render_inline(FormComponent.new(menu_item: menu_item))

        assert_selector "form[action='/admin/menu_items/#{menu_item.id}']"
        assert_selector "input[type='hidden'][name='menu_item[category_id]']", count: 0, visible: :all
        assert_selector "input[name='menu_item[name]'][value='Kebab']"
        assert_selector "input[type='submit'][value='Enregistrer le plat']"
      end

      test "plat invalide : affiche les erreurs du modèle" do
        menu_item = @category.menu_items.build(restaurant: @restaurant, name: "", price_cents: 850,
                                               station: "cuisine")
        menu_item.valid?

        render_inline(FormComponent.new(menu_item: menu_item))

        assert_selector ".bip-form-errors[role='alert']"
        assert_selector ".bip-form-errors li", text: "Le nom est obligatoire"
      end
    end
  end
end
