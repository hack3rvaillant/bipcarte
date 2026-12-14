require "test_helper"

class OptionTest < ActiveSupport::TestCase
  setup do
    @restaurant = Restaurant.create!(name: "Test Resto", slug: "test-options")
    @category = @restaurant.categories.create!(name: "Kebabs")
    @item = @restaurant.menu_items.create!(category: @category, name: "Kebab", price_cents: 850)
    @group = @item.option_groups.create!(name: "Sauce", min_sel: 1, max_sel: 2)
  end

  test "option valide avec nom et supplément entier positif ou nul" do
    option = @group.options.create!(name: "Blanche", price_delta_cents: 0)
    supplement = @group.options.create!(name: "Cheddar", price_delta_cents: 80)

    assert_equal 0, option.price_delta_cents
    assert_equal 80, supplement.price_delta_cents
  end

  test "refuse un nom vide ou un delta non entier" do
    assert_not @group.options.new(name: "", price_delta_cents: 0).valid?
    assert_not @group.options.new(name: "Cheddar", price_delta_cents: 1.5).valid?
  end

  test "refuse un delta négatif" do
    option = @group.options.new(name: "Sans sauce", price_delta_cents: -50)

    assert_not option.valid?
    assert option.errors[:price_delta_cents].any?
  end

  test "convertit un supplément saisi en euros (virgule ou point) en centimes" do
    assert_equal 80, build_option_with("0,80").price_delta_cents
    assert_equal 100, build_option_with("1,00").price_delta_cents
    assert_equal 150, build_option_with("1.5").price_delta_cents
    assert_equal 0, build_option_with("0").price_delta_cents
  end

  test "rejette un supplément en euros non numérique ou négatif" do
    %w[abc -1,00 -0.50].each do |saisie|
      option = build_option_with(saisie)

      assert_not option.valid?, "#{saisie.inspect} doit être rejeté"
      assert option.errors[:price_delta_cents].any?
    end
  end

  test "refuse un supplément en euros vide" do
    option = build_option_with("")

    assert_not option.valid?
    assert option.errors[:price_delta_cents].any?
  end

  test "expose le supplément formaté en euros pour le formulaire" do
    assert_equal "0.80", @group.options.new(price_delta_cents: 80).price_delta_euros
    assert_equal "1.50", @group.options.new(price_delta_cents: 150).price_delta_euros
    assert_nil Option.euros_to_cents(nil)
  end

  test "convertir zéro euro et un entier de centimes" do
    assert_equal 0, Option.euros_to_cents("0,00")
    assert_equal 100, Option.euros_to_cents("1")
    assert_equal 80, Option.euros_to_cents(" 0,80 ")
  end

  test "position négative refusée" do
    assert_not @group.options.new(name: "Blanche", price_delta_cents: 0, position: -1).valid?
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

  test "move_up et move_down échangent la position avec l'option voisine" do
    blanche = @group.options.create!(name: "Blanche", price_delta_cents: 0, position: 0)
    harissa = @group.options.create!(name: "Harissa", price_delta_cents: 0, position: 1)
    algerienne = @group.options.create!(name: "Algérienne", price_delta_cents: 50, position: 2)

    assert harissa.move_up!
    assert_equal %w[Harissa Blanche Algérienne], @group.options.reload.ordered.map(&:name)
    assert_equal [ 0, 1, 2 ], @group.options.reload.ordered.map(&:position)

    assert blanche.move_down!
    assert_equal %w[Harissa Algérienne Blanche], @group.options.reload.ordered.map(&:name)
    assert_equal [ 0, 1, 2 ], @group.options.reload.ordered.map(&:position)
    assert_not harissa.move_up!
    assert_not blanche.move_down!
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

  private

  def build_option_with(euros)
    @group.options.new(name: "Cheddar", price_delta_euros: euros)
  end
end
