require "test_helper"

class CategoryTest < ActiveSupport::TestCase
  setup do
    @restaurant = Restaurant.create!(name: "Test Resto", slug: "test-categorie")
  end

  test "nom unique par restaurant mais réutilisable ailleurs" do
    @restaurant.categories.create!(name: "Boissons")
    assert_not @restaurant.categories.new(name: "Boissons").valid?

    autre = Restaurant.create!(name: "Autre", slug: "autre-categorie")
    assert autre.categories.new(name: "Boissons").valid?
  end

  test "position entière positive ou nulle" do
    assert_not @restaurant.categories.new(name: "Menus", position: -1).valid?
    assert_not @restaurant.categories.new(name: "Menus", position: 1.5).valid?
  end

  test "scope ordered trie par position puis id" do
    c3 = @restaurant.categories.create!(name: "Desserts", position: 2)
    c1 = @restaurant.categories.create!(name: "Menus", position: 0)
    c2 = @restaurant.categories.create!(name: "Boissons", position: 1)

    assert_equal [ c1, c2, c3 ], @restaurant.categories.ordered.to_a
  end

  test "refuse la suppression d'une catégorie qui contient des plats" do
    category = @restaurant.categories.create!(name: "Menus")
    @restaurant.menu_items.create!(category: category, name: "Kebab", price_cents: 850)

    assert_not category.destroy
    assert Category.exists?(category.id)
  end
end
