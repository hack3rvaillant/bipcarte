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

  test "move_up! et move_down! échangent la position avec le voisin du même restaurant" do
    a = @restaurant.categories.create!(name: "A", position: 0)
    b = @restaurant.categories.create!(name: "B", position: 1)
    c = @restaurant.categories.create!(name: "C", position: 2)
    autre_resto = Restaurant.create!(name: "Autre", slug: "autre-reorder")
    autre = autre_resto.categories.create!(name: "X", position: 0)

    assert c.move_up!
    assert_equal [ a.id, c.id, b.id ], @restaurant.categories.ordered.pluck(:id)
    assert_equal 0, autre.reload.position, "une catégorie d'un autre restaurant n'est pas touchée"

    assert a.move_down!
    assert_equal [ c.id, a.id, b.id ], @restaurant.categories.ordered.pluck(:id)

    assert_not c.move_up!, "déjà première : sans effet"
    assert_not b.move_down!, "déjà dernière : sans effet"
    assert_equal [ c.id, a.id, b.id ], @restaurant.categories.ordered.pluck(:id)
  end
end
