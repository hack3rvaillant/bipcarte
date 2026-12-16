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

      test "prix : placeholder 10,90, aide TTC, champs et champs accessibles" do
        menu_item = @category.menu_items.build(restaurant: @restaurant)

        render_inline(FormComponent.new(menu_item: menu_item))

        assert_selector "label[for='menu_item_price_euros']", text: "Prix TTC (€)"
        assert_selector "input#menu_item_price_euros[name='menu_item[price_euros]'][placeholder='10,90']"
        assert_selector "input[name='menu_item[name]'].min-h-11"
        assert_selector "input[name='menu_item[kcal]'][type='number'][min='0'].min-h-11"
        assert_selector "p", text: "En euros, toutes taxes comprises (ex. 10,90)."
      end

      test "labels et allergènes : chips tactiles avec libellés français" do
        menu_item = @category.menu_items.build(restaurant: @restaurant)

        render_inline(FormComponent.new(menu_item: menu_item))

        assert_selector "label[for='menu_item_labels_vegan'].min-h-11", text: "Vegan"
        assert_selector "label[for='menu_item_labels_sans_gluten'].min-h-11", text: "Sans gluten"
        assert_selector "input#menu_item_labels_vegan[name='menu_item[labels][]'][value='vegan']"
        assert_selector "label[for='menu_item_allergens_fruits_a_coque'].min-h-11", text: "Fruits à coque"
        assert_selector "input#menu_item_allergens_gluten[name='menu_item[allergens][]'][value='gluten']"
        assert_selector "input[type='hidden'][name='menu_item[labels][]'][value='']", visible: :all
        assert_selector "input[type='hidden'][name='menu_item[allergens][]'][value='']", visible: :all
      end

      test "poste en segments tactiles avec radio sélectionnée" do
        menu_item = @category.menu_items.build(restaurant: @restaurant, station: "bar")

        render_inline(FormComponent.new(menu_item: menu_item))

        assert_selector "label[for='menu_item_station_cuisine'].min-h-11", text: "Cuisine"
        assert_selector "label[for='menu_item_station_bar'].min-h-11", text: "Bar"
        assert_selector "input#menu_item_station_bar[type='radio'][checked]"
        assert_selector "input#menu_item_station_cuisine[type='radio']:not([checked])"
      end

      test "barre d'actions collante avec Enregistrer et Annuler" do
        menu_item = @category.menu_items.build(restaurant: @restaurant)

        render_inline(FormComponent.new(menu_item: menu_item))

        assert_selector "form > div.sticky.bottom-0"
        assert_selector "input[type='submit'][value='Créer le plat'].min-h-12"
        assert_selector "a[href='/admin/menu']", text: "Annuler"
      end

      test "photo : état vide explicite sans photo" do
        menu_item = @category.menu_items.build(restaurant: @restaurant)

        render_inline(FormComponent.new(menu_item: menu_item))

        assert_selector "div[data-controller='photo-preview']"
        assert_selector "input#menu_item_photo[type='file'][accept='image/jpeg,image/png,image/webp']"
        assert_selector "p", text: "Aucune photo pour le moment — le plat s'affichera sans image."
        assert_no_selector "button", text: "Supprimer la photo"
      end

      test "photo existante : aperçu et bouton Supprimer reliés au formulaire de suppression" do
        menu_item = @category.menu_items.create!(restaurant: @restaurant, name: "Kebab", price_cents: 850,
                                                 station: "cuisine", available: true)
        menu_item.photo.attach(io: File.open(file_fixture("plat.png")), filename: "plat.png", content_type: "image/png")

        render_inline(FormComponent.new(menu_item: menu_item))

        assert_selector "img[alt='Photo actuelle : Kebab']"
        assert_selector "p", text: "Photo actuelle enregistrée."
        assert_selector "button[type='submit'][form='delete_photo_form']", text: "Supprimer la photo"
        assert_selector "form#delete_photo_form[action='/admin/menu_items/#{menu_item.id}/photo'] input[name='_method'][value='delete']",
                        visible: :all
      end

      test "erreurs : aria-invalid et aria-describedby sur les champs fautifs" do
        menu_item = @category.menu_items.build(restaurant: @restaurant, name: "", price_cents: nil,
                                               station: "plonge")
        menu_item.valid?

        render_inline(FormComponent.new(menu_item: menu_item))

        assert_selector "input#menu_item_name[aria-invalid='true']"
        assert_selector "input#menu_item_price_euros[aria-invalid='true'][aria-describedby~='menu_item_price_euros-error']"
        assert_selector "input#menu_item_station_cuisine[aria-invalid='true']"
        assert_selector "p#menu_item_station-error", text: /Poste invalide/
      end
    end
  end
end
