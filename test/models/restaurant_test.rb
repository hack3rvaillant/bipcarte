require "test_helper"

class RestaurantTest < ActiveSupport::TestCase
  test "slug valide, unique et utilisé comme paramètre d'URL" do
    restaurant = Restaurant.create!(name: "Kebab du Coin", slug: "kebab-du-coin")
    assert_equal "kebab-du-coin", restaurant.to_param

    doublon = Restaurant.new(name: "Doublon", slug: "kebab-du-coin")
    assert_not doublon.valid?
    assert doublon.errors[:slug].any?
  end

  test "refuse un slug avec majuscules, espaces ou accents" do
    %w[Kebab\ du\ Coin kebab_du_coin café].each do |slug|
      restaurant = Restaurant.new(name: "Test", slug: slug)
      assert_not restaurant.valid?, "slug refusé attendu : #{slug.inspect}"
    end
  end

  test "exige un nom" do
    assert_not Restaurant.new(slug: "sans-nom").valid?
  end

  test "supprime en cascade tables, catégories, plats et commandes" do
    restaurant = Restaurant.create!(name: "Resto", slug: "resto-cascade")
    table = restaurant.tables.create!(label: "Table 1")
    category = restaurant.categories.create!(name: "Menus")
    restaurant.menu_items.create!(category: category, name: "Menu", price_cents: 1000)
    restaurant.orders.create!(table: table)

    assert_difference -> { Table.count } => -1,
                      -> { Category.count } => -1,
                      -> { MenuItem.count } => -1,
                      -> { Order.count } => -1 do
      restaurant.destroy!
    end
  end
end
