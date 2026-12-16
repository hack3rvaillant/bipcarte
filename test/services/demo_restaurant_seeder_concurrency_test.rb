require "test_helper"

# Backpressure T2 / COM-129 : un double-clic simultané sur le seeder de démo ne
# doit produire aucun doublon. Le verrou de ligne sur le restaurant
# (SELECT ... FOR UPDATE via restaurant.with_lock) sérialise les deux runs.
class DemoRestaurantSeederConcurrencyTest < ActiveSupport::TestCase
  # Threads avec transactions indépendantes : pas de transaction de test englobante.
  self.use_transactional_tests = false

  def setup_fixtures; end
  def teardown_fixtures; end

  setup do
    @slug = "demo-seed-concurrency-#{SecureRandom.hex(4)}"
    @restaurant = Restaurant.create!(name: "Concurrence démo", slug: @slug)
  end

  teardown do
    Restaurant.where("slug LIKE ?", "#{@slug}%").find_each(&:destroy!)
  end

  test "deux exécutions concurrentes ne créent aucun doublon (relancé 3 fois)" do
    3.times do |round|
      restaurant = Restaurant.create!(name: "Concurrence démo #{round}", slug: "#{@slug}-#{round}")
      go = Queue.new
      results = Array.new(2)

      threads = 2.times.map do |index|
        Thread.new do
          ActiveRecord::Base.connection_pool.with_connection do
            go.pop
            results[index] = DemoRestaurantSeeder.call(restaurant: Restaurant.find(restaurant.id))
          end
        end
      end

      2.times { go << :go }
      threads.each(&:join)

      assert_equal 4, restaurant.categories.count, "round #{round} : catégories"
      assert_equal 10, restaurant.menu_items.count, "round #{round} : plats"
      assert_equal 4, restaurant.tables.count, "round #{round} : tables"
      assert_equal restaurant.categories.pluck(:name).uniq.size, restaurant.categories.count
      assert_equal restaurant.menu_items.pluck(:name).uniq.size, restaurant.menu_items.count
      assert_equal restaurant.tables.pluck(:label).uniq.size, restaurant.tables.count

      OptionGroup.joins(:menu_item).where(menu_items: { restaurant_id: restaurant.id }).group(:menu_item_id, :name)
        .having("COUNT(*) > 1").count.tap do |duplicates|
          assert_empty duplicates, "round #{round} : groupes d'options en double"
        end
      Option.joins(:group).where(option_groups: { menu_item_id: restaurant.menu_items.select(:id) })
        .group(:group_id, :name).having("COUNT(*) > 1").count.tap do |duplicates|
          assert_empty duplicates, "round #{round} : options en double"
        end

      # Un seul des deux runs a créé les données, l'autre les a trouvées.
      assert_equal 1, results.count(&:created_anything?), "round #{round}"
      assert_equal 1, results.count(&:already_present?), "round #{round}"
    end
  end
end
