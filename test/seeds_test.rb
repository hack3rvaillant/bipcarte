require "test_helper"

# Verrouille db/seeds.rb : carte complète, commandes de démo dans tous les
# statuts (dev/staging seulement), idempotence et isolation des autres restos.
class SeedsTest < ActiveSupport::TestCase
  setup do
    @other_restaurant = restaurants(:bipcarte)
    @other_table = @other_restaurant.tables.create!(label: "Table 1", token: "autre-token-1")
    @other_category = @other_restaurant.categories.create!(name: "Carte maison", position: 0)
    @other_item = @other_restaurant.menu_items.create!(
      category: @other_category, name: "Plat maison", price_cents: 500, station: "cuisine"
    )
    @previous_demo_env = ENV["SEED_DEMO_ORDERS"]
  end

  teardown do
    if @previous_demo_env.nil?
      ENV.delete("SEED_DEMO_ORDERS")
    else
      ENV["SEED_DEMO_ORDERS"] = @previous_demo_env
    end
  end

  def run_seeds
    capture_io { load Rails.root.join("db/seeds.rb") }
    Restaurant.find_by!(slug: "bipcarte")
  end

  def demo_state(restaurant)
    {
      tables: restaurant.tables.count,
      categories: restaurant.categories.count,
      menu_items: restaurant.menu_items.count,
      option_groups: OptionGroup.joins(:menu_item).where(menu_items: { restaurant_id: restaurant.id }).count,
      options: Option.joins(:group).where(option_groups: { menu_item_id: restaurant.menu_items.select(:id) }).count,
      orders: restaurant.orders.count,
      rounds: OrderRound.joins(:order).where(orders: { restaurant_id: restaurant.id }).count,
      items: OrderItem.joins(:round).where(order_rounds: { order_id: restaurant.orders.select(:id) }).count,
      events: OrderEvent.joins(:order).where(orders: { restaurant_id: restaurant.id }).count,
      tickets: restaurant.orders.order(:ticket_number).pluck(:ticket_number),
      statuses: restaurant.orders.order(:ticket_number).pluck(:status)
    }
  end

  test "la carte est complète : 10 tables, 6 catégories, 25 plats, 30 groupes d'options" do
    ENV["SEED_DEMO_ORDERS"] = "true"
    restaurant = run_seeds

    assert_equal "Kebab du Coin", restaurant.name
    assert_equal 10, restaurant.tables.active.count
    assert_equal 6, restaurant.categories.count
    assert_equal 25, restaurant.menu_items.count
    assert_equal 30, OptionGroup.joins(:menu_item).where(menu_items: { restaurant_id: restaurant.id }).count
    assert User.exists?(email_address: "admin@bipcarte.fr", restaurant: restaurant)

    # Les 14 allergènes INCO sont couverts par au moins un plat.
    covered = restaurant.menu_items.pluck(:allergens).flatten.uniq
    assert_equal MenuItem::ALLERGENS.sort, (covered & MenuItem::ALLERGENS).sort

    # Photos placeholder locales uniquement (aucune URL externe).
    assert restaurant.menu_items.all? { |item| item.photo_url.to_s.start_with?("/menu/") }
  end

  test "les commandes de démo couvrent tous les statuts, tour 2, options, notes, postes et rupture" do
    ENV["SEED_DEMO_ORDERS"] = "true"
    restaurant = run_seeds
    orders = restaurant.orders.for_day(Date.current)

    assert_equal 4, orders.count
    assert_equal %w[preparing ready received served], orders.pluck(:status).sort
    assert_equal [ 1, 2, 3, 4 ], orders.pluck(:ticket_number).sort

    # Tour 2 (F07) sur une table, avec un second tour composé uniquement de boissons (bar).
    two_rounds = orders.select { |order| order.order_rounds.count == 2 }
    assert_equal 1, two_rounds.size
    second_round = two_rounds.first.order_rounds.find_by!(round_number: 2)
    assert_equal [ "bar" ], second_round.order_items.pluck(:station).uniq
    assert_equal [ 1, 2 ], two_rounds.first.order_rounds.order(:round_number).pluck(:round_number)

    # Options/suppléments (dont un supplément payant) et notes client (F05).
    items = OrderItem.joins(:round).where(order_rounds: { order_id: orders.select(:id) })
    with_options = items.where("jsonb_array_length(options_snapshot) > 0")
    assert with_options.exists?
    assert with_options.any? do |item|
      item.options_snapshot_list.any? { |option| option["price_delta_cents"].positive? }
    end
    assert items.where.not(note: [ nil, "" ]).exists?
    assert_equal "Sans oignons", items.find_by!(name_snapshot: "Kebab classique").note

    # Postes cuisine + bar dans une même commande (F23).
    assert_equal %w[bar cuisine], items.pluck(:station).uniq.sort
    first_order = orders.find_by!(ticket_number: 1)
    assert_equal %w[bar cuisine],
      OrderItem.where(round_id: first_order.order_rounds.select(:id)).pluck(:station).uniq.sort

    # Rupture « épuisé » (F28) pour démontrer l'interrupteur.
    assert_equal false, restaurant.menu_items.find_by!(name: DemoOrdersSeeder::SOLD_OUT_ITEM_NAME).available

    # Aucune PII : le modèle Order n'a ni nom, ni e-mail, ni téléphone client.
    pii_columns = %w[client_name client_email client_phone customer_name customer_email customer_phone]
    assert_empty pii_columns & Order.column_names
  end

  test "la seed est idempotente : rejouer ne crée ni doublon ni erreur" do
    ENV["SEED_DEMO_ORDERS"] = "true"
    restaurant = run_seeds
    first_state = demo_state(restaurant)

    run_seeds
    restaurant.reload

    assert_equal first_state, demo_state(restaurant)
    assert_equal 4, Order.where(restaurant_id: restaurant.id).count
  end

  test "la seed ne touche pas aux autres restaurants" do
    ENV["SEED_DEMO_ORDERS"] = "true"
    run_seeds

    assert_equal 1, @other_restaurant.tables.count
    assert_equal 1, @other_restaurant.categories.count
    @other_item.reload
    assert_equal "Plat maison", @other_item.name
    assert_equal 500, @other_item.price_cents
    assert_equal 0, @other_restaurant.orders.count
  end

  test "sans activation démo, aucune commande de démo ni rupture n'est créée" do
    ENV.delete("SEED_DEMO_ORDERS")
    restaurant = run_seeds

    assert_equal 0, restaurant.orders.count
    assert restaurant.menu_items.find_by!(name: DemoOrdersSeeder::SOLD_OUT_ITEM_NAME).available
  end
end
