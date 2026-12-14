require "components/component_test_case"

module Admin
  class FormErrorsComponentTest < ComponentTestCase
    setup do
      @restaurant = restaurants(:bipcarte)
    end

    test "n'affiche rien sans erreur" do
      category = Category.new(restaurant: @restaurant, name: "Kebabs", position: 0)
      category.valid?

      render_inline(FormErrorsComponent.new(object: category))

      assert_no_selector "div.errors"
      assert_empty rendered_content.strip
    end

    test "affiche le bandeau d'erreur et les messages" do
      category = Category.new(restaurant: @restaurant, name: "", position: 0)
      category.valid?

      render_inline(FormErrorsComponent.new(object: category))

      assert_selector "div.errors[role='alert']"
      assert_selector "div.errors p", text: "Le formulaire contient des erreurs :"
      assert_selector "div.errors ul li", text: "Le nom est obligatoire"
    end

    test "échappe les messages contenant du HTML" do
      category = Category.new(restaurant: @restaurant, name: "Kebabs", position: 0)
      category.valid?
      category.errors.add(:name, "<script>alert(1)</script>")

      render_inline(FormErrorsComponent.new(object: category))

      assert_no_selector "script"
      assert_includes rendered_content, "&lt;script&gt;alert(1)&lt;/script&gt;"
    end
  end
end
