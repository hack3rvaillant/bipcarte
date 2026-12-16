require "test_helper"

class OptionGroupTest < ActiveSupport::TestCase
  setup do
    @restaurant = Restaurant.create!(name: "Test Resto", slug: "test-option-groups")
    @category = @restaurant.categories.create!(name: "Burgers")
    @item = @restaurant.menu_items.create!(category: @category, name: "Burger", price_cents: 900)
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
    assert_equal I18n.t("bipcarte.models.option_group.constraints.range", min: 1, max: 2),
      @item.option_groups.create!(name: "E", min_sel: 1, max_sel: 2).constraint_label
  end

  test "groupe obligatoire avec min_sel à 0 est refusé" do
    group = @item.option_groups.new(name: "Sauce", required: true, min_sel: 0, max_sel: 2)

    assert_not group.valid?
    assert_includes group.errors[:min_sel], "doit être supérieur ou égal à 1 quand le groupe est obligatoire"
  end

  test "groupe obligatoire avec min_sel à 1 est valide" do
    group = @item.option_groups.new(name: "Sauce", required: true, min_sel: 1, max_sel: 2)

    assert group.valid?
  end

  test "groupe facultatif avec min_sel à 0 est valide" do
    group = @item.option_groups.new(name: "Suppléments", required: false, min_sel: 0, max_sel: 3)

    assert group.valid?
  end

  test "max_sel inférieur à min_sel est refusé avec un message français" do
    group = @item.option_groups.new(name: "Sauce", min_sel: 2, max_sel: 1)

    assert_not group.valid?
    assert_includes group.errors[:max_sel], "doit être supérieur ou égal à min_sel"
  end

  test "max_sel supérieur au nombre d'options actuel est accepté" do
    group = @item.option_groups.new(name: "Sauce", min_sel: 0, max_sel: 4)
    group.options.build(name: "Blanche", price_delta_cents: 0)

    assert group.valid?, "les options peuvent être ajoutées après le groupe"
  end

  test "position négative refusée" do
    group = @item.option_groups.new(name: "Sauce", min_sel: 0, max_sel: 1, position: -1)

    assert_not group.valid?
    assert group.errors[:position].any?
  end

  test "nom vide refusé avec un message français" do
    group = @item.option_groups.new(name: "", min_sel: 0, max_sel: 1)

    assert_not group.valid?
    assert_includes group.errors[:name], "doit être rempli"
  end

  test "groupe obligatoire sans bornes chiffrées reste invalide sans erreur serveur" do
    group = @item.option_groups.new(name: "Sauce", required: true, min_sel: nil, max_sel: nil)

    assert_not group.valid?
    assert group.errors[:min_sel].any?
    assert group.errors[:max_sel].any?
  end

  test "move_up sur un groupe non enregistré ne fait rien" do
    assert_not @item.option_groups.new(name: "Fantôme", min_sel: 0, max_sel: 1).move_up!
  end

  test "move_up et move_down échangent la position avec le groupe voisin" do
    sauce = @item.option_groups.create!(name: "Sauce", min_sel: 0, max_sel: 1, position: 0)
    taille = @item.option_groups.create!(name: "Taille", min_sel: 0, max_sel: 1, position: 1)
    extras = @item.option_groups.create!(name: "Extras", min_sel: 0, max_sel: 3, position: 2)

    assert taille.move_up!
    assert_equal %w[Taille Sauce Extras], @item.option_groups.reload.ordered.map(&:name)
    assert_equal [ 0, 1, 2 ], @item.option_groups.reload.ordered.map(&:position)

    assert sauce.move_down!
    assert_equal %w[Taille Extras Sauce], @item.option_groups.reload.ordered.map(&:name)
    assert_equal [ 0, 1, 2 ], @item.option_groups.reload.ordered.map(&:position)
  end

  test "move_up sur le premier groupe et move_down sur le dernier sont sans effet" do
    sauce = @item.option_groups.create!(name: "Sauce", min_sel: 0, max_sel: 1, position: 0)
    taille = @item.option_groups.create!(name: "Taille", min_sel: 0, max_sel: 1, position: 1)

    assert_not sauce.move_up!
    assert_not taille.move_down!
    assert_equal %w[Sauce Taille], @item.option_groups.reload.ordered.map(&:name)
  end
end
