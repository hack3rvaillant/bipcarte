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

  test "dérive le slug du nom quand aucun slug n'est fourni, avec suffixe si collision" do
    first = Restaurant.create!(name: "Kebab du Coin")
    assert_equal "kebab-du-coin", first.slug

    second = Restaurant.create!(name: "Kebab du Coin")
    assert_equal "kebab-du-coin-2", second.slug

    third = Restaurant.create!(name: "Kebab du Coin")
    assert_equal "kebab-du-coin-3", third.slug
  end

  test "trial? et trial_expired? distinguent hors essai, essai en cours et essai expiré" do
    hors_essai = Restaurant.create!(name: "Hors essai", slug: "hors-essai")
    assert_not hors_essai.trial?
    assert_not hors_essai.trial_expired?

    en_cours = Restaurant.create!(name: "En cours", slug: "en-cours", trial_ends_at: 2.days.from_now)
    assert en_cours.trial?
    assert_not en_cours.trial_expired?

    travel 3.days do
      assert_not en_cours.trial?, "un essai expiré n'est plus un essai en cours"
      assert en_cours.trial_expired?
    end
  end

  test "borne d'expiration de l'essai : valide jusqu'à trial_ends_at inclus, expiré au-delà" do
    ends_at = Time.utc(2026, 12, 30, 10, 0, 0)
    restaurant = Restaurant.create!(name: "Borne essai", slug: "borne-essai", trial_ends_at: ends_at)

    travel_to(ends_at - 1.second) do
      assert restaurant.trial?
      assert_not restaurant.trial_expired?
    end

    travel_to(ends_at) do
      assert restaurant.trial?
      assert_not restaurant.trial_expired?
    end

    travel_to(ends_at + 1.second) do
      assert_not restaurant.trial?
      assert restaurant.trial_expired?
    end
  end

  test "mode de service par défaut : comptoir" do
    restaurant = Restaurant.create!(name: "Mode défaut", slug: "mode-defaut")

    assert_equal "comptoir", restaurant.service_mode
    assert restaurant.comptoir?
    assert_not restaurant.service_table?
    assert_equal "Enlèvement au comptoir", restaurant.service_mode_label
    assert_equal "Appel au comptoir", restaurant.kitchen_service_mode_label
  end

  test "mode de service service_table accepté, libellés associés" do
    restaurant = Restaurant.create!(name: "Mode table", slug: "mode-table", service_mode: "service_table")

    assert restaurant.service_table?
    assert_not restaurant.comptoir?
    assert_equal "Service à table", restaurant.service_mode_label
    assert_equal "Service à table", restaurant.kitchen_service_mode_label
  end

  test "refuse une valeur de mode de service inconnue" do
    restaurant = Restaurant.new(name: "Mode inconnu", slug: "mode-inconnu", service_mode: "livraison")

    assert_not restaurant.valid?
    assert restaurant.errors[:service_mode].any?
  end

  test "bascule du mode de service à tout moment" do
    restaurant = Restaurant.create!(name: "Bascule", slug: "bascule")
    restaurant.update!(service_mode: "service_table")
    assert restaurant.reload.service_table?

    restaurant.update!(service_mode: "comptoir")
    assert restaurant.reload.comptoir?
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
