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

    assert_equal attendu, MenuItem.allergen_labels
    assert_equal MenuItem::ALLERGENS.sort, MenuItem.allergen_labels.keys.sort
    assert_equal I18n.t("bipcarte.models.menu_item.allergens.gluten"), MenuItem.allergen_labels["gluten"]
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
    assert_equal I18n.t("bipcarte.models.menu_item.labels.vegetarien"), MenuItem.label_names["vegetarien"]
  end

  test "price_label formate le prix TTC en français avec espace et euro" do
    item = @restaurant.menu_items.create!(category: @category, name: "Kebab", price_cents: 850, station: "cuisine")
    assert_equal "8,50 €", item.price_label
    assert_equal "2,00 €", @restaurant.menu_items.create!(category: @category, name: "Eau", price_cents: 200).price_label
    assert_equal "0,00 €", @restaurant.menu_items.create!(category: @category, name: "Offert", price_cents: 0).price_label
    assert_equal "12,05 €", @restaurant.menu_items.create!(category: @category, name: "Menu", price_cents: 1205).price_label
  end

  test "price_euros convertit une saisie en euros (virgule ou point) en centimes" do
    { "8,50" => 850, "8.5" => 850, "8" => 800, " 12,00 " => 1200, "0,99" => 99 }.each do |saisie, cents|
      item = @restaurant.menu_items.new(category: @category, name: "Plat", station: "cuisine", price_euros: saisie)

      assert item.valid?, "saisie valide attendue pour #{saisie.inspect} (#{item.errors.full_messages.join(', ')})"
      assert_equal cents, item.price_cents, "conversion attendue pour #{saisie.inspect}"
    end
  end

  test "price_euros rejette vide, non numérique, négatif et plus de deux décimales" do
    { "" => /obligatoire/i, "abc" => /valide/i, "-5" => /négatif/i, "8,555" => /valide/i }.each do |saisie, motif|
      item = @restaurant.menu_items.new(category: @category, name: "Plat", station: "cuisine", price_euros: saisie)

      assert_not item.valid?, "saisie refusée attendue pour #{saisie.inspect}"
      assert item.errors[:price_cents].any?, "erreur attendue sur le prix pour #{saisie.inspect}"
      assert_match motif, item.errors[:price_cents].join(" "), "message attendu pour #{saisie.inspect}"
    end
  end

  test "price_euros réaffiche la saisie brute tant que l'objet n'est pas rechargé" do
    assert_equal "8,50", @restaurant.menu_items.new(price_euros: "8,50").price_euros
    assert_equal "8.50", @restaurant.menu_items.new(price_cents: 850).price_euros
    assert_nil @restaurant.menu_items.new.price_euros
  end

  test "move_up! et move_down! échangent la position avec le voisin de la même catégorie" do
    a = @restaurant.menu_items.create!(category: @category, name: "A", price_cents: 100, position: 0)
    b = @restaurant.menu_items.create!(category: @category, name: "B", price_cents: 200, position: 1)
    c = @restaurant.menu_items.create!(category: @category, name: "C", price_cents: 300, position: 2)
    autre_categorie = @restaurant.categories.create!(name: "Autre")
    d = @restaurant.menu_items.create!(category: autre_categorie, name: "D", price_cents: 400, position: 0)

    assert c.move_up!
    assert_equal [ a.id, c.id, b.id ], @category.menu_items.order(:position, :id).pluck(:id)
    assert_equal 0, d.reload.position, "un plat d'une autre catégorie n'est pas réordonné"

    assert a.move_down!
    assert_equal [ c.id, a.id, b.id ], @category.menu_items.order(:position, :id).pluck(:id)

    assert_not c.move_up!, "déjà premier : sans effet"
    assert_not b.move_down!, "déjà dernier : sans effet"
    assert_equal [ c.id, a.id, b.id ], @category.menu_items.order(:position, :id).pluck(:id)
  end

  test "move_up! normalise des positions en doublon" do
    a = @restaurant.menu_items.create!(category: @category, name: "A", price_cents: 100, position: 5)
    b = @restaurant.menu_items.create!(category: @category, name: "B", price_cents: 200, position: 5)

    assert b.move_up!
    assert_equal [ b.id, a.id ], @category.menu_items.order(:position, :id).pluck(:id)
    assert_equal [ 0, 1 ], @category.menu_items.order(:position, :id).pluck(:position)
  end
end
