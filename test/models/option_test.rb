require "test_helper"

class OptionTest < ActiveSupport::TestCase
  setup do
    @restaurant = Restaurant.create!(name: "Test Resto", slug: "test-options")
    @category = @restaurant.categories.create!(name: "Kebabs")
    @item = @restaurant.menu_items.create!(category: @category, name: "Kebab", price_cents: 850)
    @group = @item.option_groups.create!(name: "Sauce", min_sel: 1, max_sel: 2)
  end

  test "option valide avec nom et supplément entier (négatif autorisé)" do
    option = @group.options.create!(name: "Blanche", price_delta_cents: 0)
    reduction = @group.options.create!(name: "Sans sauce", price_delta_cents: -50)

    assert_equal 0, option.price_delta_cents
    assert_equal(-50, reduction.price_delta_cents)
  end

  test "refuse un nom vide ou un delta non entier" do
    assert_not @group.options.new(name: "", price_delta_cents: 0).valid?
    assert_not @group.options.new(name: "Cheddar", price_delta_cents: 1.5).valid?
  end

  test "scope ordered trie par position puis id" do
    o2 = @group.options.create!(name: "Harissa", position: 2, price_delta_cents: 0)
    o1 = @group.options.create!(name: "Blanche", position: 1, price_delta_cents: 0)

    assert_equal [ o1, o2 ], @group.options.ordered.to_a
  end

  test "la suppression d'un groupe d'options supprime ses options" do
    @group.options.create!(name: "Blanche", price_delta_cents: 0)

    assert_difference -> { Option.count } => -1 do
      @group.destroy!
    end
  end

  test "groupe avec max_sel négatif refusé" do
    assert_not @item.option_groups.new(name: "Taille", min_sel: 0, max_sel: -1).valid?
  end

  test "price_delta_label formate le supplément en euros, signe + si positif, rien si nul" do
    assert_equal "0,00 €", @group.options.create!(name: "Blanche", price_delta_cents: 0).price_delta_label
    assert_equal "+0,80 €", @group.options.create!(name: "Cheddar", price_delta_cents: 80).price_delta_label
    assert_equal "+2,00 €", @group.options.create!(name: "Extra viande", price_delta_cents: 200).price_delta_label
    assert_equal "-0,50 €", @group.options.create!(name: "Sans sauce", price_delta_cents: -50).price_delta_label
  end
end
