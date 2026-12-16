# Seeder de démonstration en 1 clic (T2 / COM-129) : injecte dans UN restaurant
# un jeu de démo léger et réaliste (4 catégories, 10 plats avec options, 4
# tables avec QR) à partir du jeu de données partagé `DemoMenuData`.
#
# - strictement scopé au restaurant passé en argument ;
# - idempotent : find_or_create uniquement, jamais de mise à jour ni de
#   suppression (les plats/tables ajoutés ou modifiés par le gérant sont
#   préservés, et un 2e clic ne crée aucun doublon) ;
# - concurrent : verrou de ligne sur le restaurant (`with_lock`) à l'intérieur
#   de la transaction, pour qu'un double-clic simultané ne produise aucun
#   doublon ;
# - atomique : toute erreur de validation (create!) annule la transaction.
class DemoRestaurantSeeder
  Result = Struct.new(
    :created_categories, :created_menu_items, :created_option_groups, :created_options, :created_tables,
    :total_categories, :total_menu_items, :total_tables,
    keyword_init: true
  ) do
    def created_anything?
      [ created_categories, created_menu_items, created_tables ].any?(&:positive?)
    end

    def already_present?
      !created_anything?
    end
  end

  def self.call(restaurant:)
    new(restaurant: restaurant).call
  end

  def initialize(restaurant:)
    @restaurant = restaurant
  end

  def call
    raise ArgumentError, "Restaurant persisté requis" unless @restaurant&.persisted?

    counts = Hash.new(0)

    Restaurant.transaction do
      @restaurant.with_lock do
        seed_menu(counts)
        seed_tables(counts)
      end
    end

    Result.new(
      created_categories: counts[:categories],
      created_menu_items: counts[:menu_items],
      created_option_groups: counts[:option_groups],
      created_options: counts[:options],
      created_tables: counts[:tables],
      total_categories: @restaurant.categories.count,
      total_menu_items: @restaurant.menu_items.count,
      total_tables: @restaurant.tables.count
    )
  end

  private
    def seed_menu(counts)
      DemoMenuData.demo_menu.each do |category_name, items|
        category = find_or_create_category(category_name, counts)

        items.each do |item_data|
          item = find_or_create_menu_item(category, category_name, item_data, counts)
          seed_option_groups(item, item_data.last, counts)
        end
      end
    end

    def find_or_create_category(category_name, counts)
      existing = @restaurant.categories.find_by(name: category_name)
      return existing if existing

      counts[:categories] += 1
      @restaurant.categories.create!(
        name: category_name,
        position: (@restaurant.categories.maximum(:position) || -1) + 1
      )
    end

    def find_or_create_menu_item(category, category_name, item_data, counts)
      name, description, price_cents, kcal, labels, allergens, station, = item_data
      existing = category.menu_items.find_by(name: name)
      return existing if existing

      counts[:menu_items] += 1
      @restaurant.menu_items.create!(
        category: category,
        name: name,
        description: description,
        price_cents: price_cents,
        kcal: kcal,
        labels: labels,
        allergens: allergens,
        station: station,
        photo_url: DemoMenuData::CATEGORY_PLACEHOLDERS.fetch(category_name),
        available: true,
        position: (category.menu_items.maximum(:position) || -1) + 1
      )
    end

    def seed_option_groups(item, groups, counts)
      groups.each_with_index do |(group_name, attrs), group_index|
        group = item.option_groups.find_by(name: group_name)
        unless group
          counts[:option_groups] += 1
          group = item.option_groups.create!(
            name: group_name,
            required: attrs[:required],
            min_sel: attrs[:min_sel],
            max_sel: attrs[:max_sel],
            position: group_index
          )
        end
        seed_options(group, attrs[:options], counts)
      end
    end

    def seed_options(group, options, counts)
      options.each_with_index do |(option_name, delta), option_index|
        next if group.options.exists?(name: option_name)

        counts[:options] += 1
        group.options.create!(name: option_name, price_delta_cents: delta, position: option_index)
      end
    end

    def seed_tables(counts)
      DemoMenuData::DEMO_TABLE_LABELS.each do |label|
        next if @restaurant.tables.exists?(label: label)

        counts[:tables] += 1
        @restaurant.tables.create!(label: label, active: true)
      end
    end
end
