require "test_helper"
require "rake"

class OpsPurgeExpiredOrdersRakeTaskTest < ActiveSupport::TestCase
  setup do
    Rails.application.load_tasks unless Rake::Task.task_defined?("ops:purge_expired_orders")
    @restaurant = Restaurant.create!(name: "Test Resto", slug: "test-resto-rake")
    @table = @restaurant.tables.create!(label: "Table 1")
    @category = @restaurant.categories.create!(name: "Kebabs", position: 0)
    @item = @restaurant.menu_items.create!(category: @category, name: "Kebab", price_cents: 850, station: "cuisine")
  end

  def create_order(date:)
    order = @restaurant.orders.create!(table: @table, ticket_date: date)
    order.order_events.create!(to_status: "received")
    round = order.order_rounds.create!
    round.order_items.create!(menu_item: @item, name_snapshot: "Kebab", unit_price_cents: 850, qty: 1, station: "cuisine")
    order
  end

  def run_task
    Rake::Task["ops:purge_expired_orders"].reenable
    capture_io { Rake::Task["ops:purge_expired_orders"].invoke }
  end

  test "ops:purge_expired_orders purge les commandes de plus de 30 jours et affiche les compteurs" do
    old_order = create_order(date: 31.days.ago.to_date)
    recent = create_order(date: 2.days.ago.to_date)

    output, = run_task

    assert_not Order.exists?(old_order.id)
    assert Order.exists?(recent.id)
    assert_includes output, "[ops:purge_expired_orders] orders=1 order_events=1 order_items=1 order_rounds=1"
  end

  test "ops:purge_expired_orders est idempotente : seconde exécution sans effet" do
    create_order(date: 31.days.ago.to_date)
    run_task

    output, = run_task

    assert_includes output, "[ops:purge_expired_orders] orders=0 order_events=0 order_items=0 order_rounds=0"
  end
end
