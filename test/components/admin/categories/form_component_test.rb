require "components/component_test_case"

module Admin
  module Categories
    class FormComponentTest < ComponentTestCase
      setup do
        @restaurant = restaurants(:bipcarte)
      end

      test "nouvelle catégorie : formulaire, champ requis et libellé de création" do
        category = Category.new(restaurant: @restaurant)

        render_inline(FormComponent.new(category: category))

        assert_selector "form[action='/admin/categories']"
        assert_selector "form label[for='category_name']", text: "Nom"
        assert_selector "form input[name='category[name]'][required]"
        assert_selector "form input[type='submit'][value='Créer la catégorie']"
      end

      test "catégorie existante : action de mise à jour, valeur et libellé d'enregistrement" do
        category = @restaurant.categories.create!(name: "Kebabs", position: 0)

        render_inline(FormComponent.new(category: category))

        assert_selector "form[action='/admin/categories/#{category.id}']"
        assert_selector "form input[name='category[name]'][value='Kebabs']"
        assert_selector "form input[type='submit'][value='Enregistrer la catégorie']"
      end

      test "catégorie invalide : affiche les erreurs du modèle" do
        category = Category.new(restaurant: @restaurant, name: "")
        category.valid?

        render_inline(FormComponent.new(category: category))

        assert_selector ".bip-form-errors[role='alert']"
        assert_selector ".bip-form-errors li", text: "Le nom est obligatoire"
      end
    end
  end
end
