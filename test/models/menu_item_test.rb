require "test_helper"

class MenuItemTest < ActiveSupport::TestCase
  setup do
    @restaurant = Restaurant.create!(name: "Test Resto", slug: "test-resto")
    @category = @restaurant.categories.create!(name: "Kebabs", position: 0)
  end

  test "lit les plats disponibles de la carte" do
    @restaurant.menu_items.create!(category: @category, name: "Kebab", price_cents: 850,
      allergens: %w[gluten lait], labels: %w[halal], station: "cuisine", available: true)
    @restaurant.menu_items.create!(category: @category, name: "Frites", price_cents: 350,
      station: "cuisine", available: false)

    disponibles = @restaurant.menu_items.available.ordered
    assert_equal [ "Kebab" ], disponibles.map(&:name)
    assert_equal 850, disponibles.first.price_cents
    assert_equal %w[gluten lait], disponibles.first.allergens
  end

  test "refuse un allergène hors liste INCO" do
    item = @restaurant.menu_items.new(category: @category, name: "Plat", price_cents: 500,
      allergens: %w[gluten plutonium], station: "cuisine")
    assert_not item.valid?
    assert item.errors[:allergens].any?
  end

  test "refuse une station inconnue" do
    item = @restaurant.menu_items.new(category: @category, name: "Plat", price_cents: 500, station: "plonge")
    assert_not item.valid?
  end

  test "option_group exige max_sel >= min_sel" do
    item = @restaurant.menu_items.create!(category: @category, name: "Plat", price_cents: 500, station: "cuisine")
    group = item.option_groups.new(name: "Sauce", min_sel: 2, max_sel: 1)
    assert_not group.valid?
  end

  test "les 14 allergènes INCO sont exposés" do
    assert_equal 14, MenuItem::ALLERGENS.size
  end
end
