require "test_helper"

class OptionGroupTest < ActiveSupport::TestCase
  setup do
    @restaurant = Restaurant.create!(name: "Test Resto", slug: "test-groupes")
    @category = @restaurant.categories.create!(name: "Kebabs")
    @item = @restaurant.menu_items.create!(category: @category, name: "Kebab", price_cents: 850)
  end

  test "single_choice? vrai uniquement quand min_sel == max_sel == 1" do
    assert @item.option_groups.create!(name: "Taille", required: true, min_sel: 1, max_sel: 1).single_choice?
    assert_not @item.option_groups.create!(name: "Sauces", required: true, min_sel: 1, max_sel: 2).single_choice?
    assert_not @item.option_groups.create!(name: "Facultatif", required: false, min_sel: 0, max_sel: 1).single_choice?
  end

  test "constraint_label affiche la contrainte min/max en français" do
    assert_equal "1 choix",
      @item.option_groups.create!(name: "A", min_sel: 1, max_sel: 1).constraint_label
    assert_equal "2 choix",
      @item.option_groups.create!(name: "B", min_sel: 2, max_sel: 2).constraint_label
    assert_equal "Jusqu'à 3 choix",
      @item.option_groups.create!(name: "C", min_sel: 0, max_sel: 3).constraint_label
    assert_equal "De 1 à 2 choix",
      @item.option_groups.create!(name: "D", min_sel: 1, max_sel: 2).constraint_label
  end
end
