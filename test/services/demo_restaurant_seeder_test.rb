require "test_helper"

class DemoRestaurantSeederTest < ActiveSupport::TestCase
  setup do
    @restaurant = Restaurant.create!(name: "Demo Seed", slug: "demo-seed-#{SecureRandom.hex(4)}")
    @other_restaurant = Restaurant.create!(name: "Autre Resto", slug: "autre-resto-#{SecureRandom.hex(4)}")
  end

  def with_demo_menu(menu)
    original = DemoMenuData.method(:demo_menu)
    DemoMenuData.define_singleton_method(:demo_menu) { menu }
    yield
  ensure
    DemoMenuData.define_singleton_method(:demo_menu, original)
  end

  def option_groups_for(restaurant)
    OptionGroup.joins(:menu_item).where(menu_items: { restaurant_id: restaurant.id })
  end

  def options_for(restaurant)
    Option.joins(:group).where(option_groups: { menu_item_id: restaurant.menu_items.select(:id) })
  end

  test "première exécution : 4 catégories, 10 plats, groupes/options et 4 tables actives avec token" do
    result = DemoRestaurantSeeder.call(restaurant: @restaurant)

    assert_equal 4, result.created_categories
    assert_equal 10, result.created_menu_items
    assert_equal 4, result.created_tables
    assert result.created_anything?
    assert_not result.already_present?
    assert_operator result.created_option_groups, :>=, 2
    assert_operator result.created_options, :>=, 2

    assert_equal 4, @restaurant.categories.count
    assert_equal 10, @restaurant.menu_items.count
    assert_equal 4, @restaurant.tables.count
    assert_equal 4, result.total_categories
    assert_equal 10, result.total_menu_items
    assert_equal 4, result.total_tables

    assert_equal %w[Table\ 1 Table\ 2 Table\ 3 Table\ 4].sort,
      @restaurant.tables.pluck(:label).sort
    assert @restaurant.tables.all?(&:active?)
    assert @restaurant.tables.all? { |table| table.token.present? }

    # Photo placeholder locale uniquement (aucune URL externe).
    assert @restaurant.menu_items.all? { |item| item.photo_url.to_s.start_with?("/menu/") }

    # Groupe obligatoire (Sauce) et groupe optionnel (Suppléments) avec deltas.
    kebab = @restaurant.menu_items.find_by!(name: "Kebab classique")
    sauce = kebab.option_groups.find_by!(name: "Sauce")
    supplements = kebab.option_groups.find_by!(name: "Suppléments")
    assert sauce.required?
    assert_operator sauce.min_sel, :>=, 1
    assert_not supplements.required?
    assert_operator supplements.options.where("price_delta_cents > 0").count, :>=, 1

    # Tous les enregistrements appartiennent au restaurant cible.
    assert @restaurant.categories.all? { |c| c.restaurant_id == @restaurant.id }
    assert @restaurant.menu_items.all? { |i| i.restaurant_id == @restaurant.id }
    assert option_groups_for(@restaurant).all? { |g| g.menu_item.restaurant_id == @restaurant.id }
    assert options_for(@restaurant).all? { |o| o.group.menu_item.restaurant_id == @restaurant.id }
  end

  test "idempotent : deuxième et troisième exécutions ne changent aucun compte" do
    DemoRestaurantSeeder.call(restaurant: @restaurant)
    counts = {
      categories: @restaurant.categories.count,
      menu_items: @restaurant.menu_items.count,
      option_groups: option_groups_for(@restaurant).count,
      options: options_for(@restaurant).count,
      tables: @restaurant.tables.count
    }

    2.times do
      result = DemoRestaurantSeeder.call(restaurant: @restaurant)

      assert_equal 0, result.created_categories
      assert_equal 0, result.created_menu_items
      assert_equal 0, result.created_option_groups
      assert_equal 0, result.created_options
      assert_equal 0, result.created_tables
      assert result.already_present?
      assert_not result.created_anything?
      assert_equal counts, {
        categories: @restaurant.categories.count,
        menu_items: @restaurant.menu_items.count,
        option_groups: option_groups_for(@restaurant).count,
        options: options_for(@restaurant).count,
        tables: @restaurant.tables.count
      }
    end
  end

  test "préserve les plats et tables ajoutés par l'utilisateur avant le 2e run" do
    DemoRestaurantSeeder.call(restaurant: @restaurant)
    category = @restaurant.categories.find_by!(name: "Burgers")
    homemade = @restaurant.menu_items.create!(
      category: category, name: "Burger maison", price_cents: 1200, station: "cuisine"
    )
    extra_table = @restaurant.tables.create!(label: "Terrasse 1", active: true)

    result = DemoRestaurantSeeder.call(restaurant: @restaurant)

    assert result.already_present?
    assert MenuItem.exists?(homemade.id)
    assert Table.exists?(extra_table.id)
    assert_equal 11, @restaurant.menu_items.count
    assert_equal 5, @restaurant.tables.count
  end

  test "ne touche jamais aux autres restaurants" do
    other_category = @other_restaurant.categories.create!(name: "Burgers", position: 0)
    other_item = @other_restaurant.menu_items.create!(
      category: other_category, name: "Cheeseburger", price_cents: 999, station: "cuisine"
    )
    other_table = @other_restaurant.tables.create!(label: "Table 1")

    DemoRestaurantSeeder.call(restaurant: @restaurant)

    assert_equal 1, @other_restaurant.categories.count
    assert_equal 1, @other_restaurant.menu_items.count
    assert_equal 1, @other_restaurant.tables.count
    assert_equal 999, other_item.reload.price_cents
    assert_equal 1, other_table.reload.label == "Table 1" ? 1 : 0
    assert_equal 0, @other_restaurant.tables.where.not(id: other_table.id).count
  end

  test "les liens carte des tables créées suivent /r/<slug>/t/<token>" do
    DemoRestaurantSeeder.call(restaurant: @restaurant)

    @restaurant.tables.each do |table|
      assert_equal "/r/#{@restaurant.slug}/t/#{table.token}", table.scan_path
    end
  end

  test "échec de validation ⇒ transaction annulée, aucune donnée partielle" do
    invalid_menu = {
      "Boissons" => [
        [ "Boisson invalide", "Prix manquant", nil, 0, [], [], "bar", {} ]
      ]
    }

    with_demo_menu(invalid_menu) do
      assert_raises(ActiveRecord::RecordInvalid) do
        DemoRestaurantSeeder.call(restaurant: @restaurant)
      end
    end

    assert_equal 0, @restaurant.categories.count
    assert_equal 0, @restaurant.menu_items.count
    assert_equal 0, @restaurant.tables.count
    assert_equal 0, option_groups_for(@restaurant).count
  end

  test "le menu de démo partage les constantes de db/seeds.rb (aucune donnée dupliquée)" do
    menu = DemoMenuData.demo_menu

    assert_equal 4, menu.size
    assert_equal 10, menu.values.sum(&:size)
    assert_equal DemoMenuData::DEMO_ITEM_NAMES.keys, menu.keys
    menu.each do |category_name, items|
      source = DemoMenuData::MENU.fetch(category_name)
      items.each do |item|
        assert_equal source.find { |source_item| source_item[0] == item[0] }, item
      end
    end
    assert menu.values.any? { |items| items.any? { |item| item.last.key?("Sauce") && item.last.key?("Suppléments") } }
  end
end
