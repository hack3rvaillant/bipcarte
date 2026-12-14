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

  test "price_euros formate le prix en euros à deux décimales" do
    item = @restaurant.menu_items.create!(category: @category, name: "Kebab", price_cents: 850, station: "cuisine")
    assert_equal "8.50", item.price_euros
    assert_equal "0.00", @restaurant.menu_items.create!(category: @category, name: "Offert", price_cents: 0).price_euros
  end

  test "refuse un label inconnu et accepte les labels autorisés" do
    assert_not @restaurant.menu_items.new(category: @category, name: "Plat", price_cents: 500,
      labels: %w[vegan bio]).valid?

    assert @restaurant.menu_items.new(category: @category, name: "Plat", price_cents: 500,
      labels: %w[vegan vegetarien sans_gluten halal]).valid?
  end

  test "refuse un prix négatif ou non entier et un kcal négatif" do
    assert_not @restaurant.menu_items.new(category: @category, name: "Plat", price_cents: -1).valid?
    assert_not @restaurant.menu_items.new(category: @category, name: "Plat", price_cents: 4.5).valid?
    assert_not @restaurant.menu_items.new(category: @category, name: "Plat", price_cents: 500, kcal: -1).valid?
    assert @restaurant.menu_items.new(category: @category, name: "Plat", price_cents: 500, kcal: nil).valid?
  end

  test "refuse un nom vide" do
    assert_not @restaurant.menu_items.new(category: @category, name: "", price_cents: 500).valid?
  end

  test "mappe les 14 allergènes INCO vers leur libellé français" do
    attendu = {
      "gluten" => "Gluten", "crustaces" => "Crustacés", "oeufs" => "Œufs",
      "poissons" => "Poissons", "arachides" => "Arachides", "soja" => "Soja",
      "lait" => "Lait", "fruits_a_coque" => "Fruits à coque", "celeri" => "Céleri",
      "moutarde" => "Moutarde", "sesame" => "Sésame", "sulfites" => "Sulfites",
      "lupin" => "Lupin", "mollusques" => "Mollusques"
    }

    assert_equal attendu, MenuItem::ALLERGEN_LABELS
    assert_equal MenuItem::ALLERGENS.sort, MenuItem::ALLERGEN_LABELS.keys.sort
  end

  test "allergen_labels renvoie les libellés français dans l'ordre du plat" do
    item = @restaurant.menu_items.create!(category: @category, name: "Kebab", price_cents: 850,
      station: "cuisine", allergens: %w[gluten oeufs fruits_a_coque])

    assert_equal [ "Gluten", "Œufs", "Fruits à coque" ], item.allergen_labels
  end

  test "label_names renvoie les libellés français des labels" do
    item = @restaurant.menu_items.create!(category: @category, name: "Plat", price_cents: 500,
      station: "cuisine", labels: %w[vegan vegetarien sans_gluten halal])

    assert_equal [ "Vegan", "Végétarien", "Sans gluten", "Halal" ], item.label_names
  end

  test "price_label formate le prix TTC en français avec espace et euro" do
    item = @restaurant.menu_items.create!(category: @category, name: "Kebab", price_cents: 850, station: "cuisine")
    assert_equal "8,50 €", item.price_label
    assert_equal "2,00 €", @restaurant.menu_items.create!(category: @category, name: "Eau", price_cents: 200).price_label
    assert_equal "0,00 €", @restaurant.menu_items.create!(category: @category, name: "Offert", price_cents: 0).price_label
    assert_equal "12,05 €", @restaurant.menu_items.create!(category: @category, name: "Menu", price_cents: 1205).price_label
  end
end
