require "test_helper"

class OrderTest < ActiveSupport::TestCase
  setup do
    @restaurant = Restaurant.create!(name: "Test Resto", slug: "test-resto")
    @table = @restaurant.tables.create!(label: "Table 1")
    @category = @restaurant.categories.create!(name: "Kebabs", position: 0)
    @item = @restaurant.menu_items.create!(category: @category, name: "Kebab", price_cents: 850, station: "cuisine")
  end

  test "les tokens de table font au moins 128 bits" do
    assert @table.token.present?
    assert_operator @table.token.length, :>=, 22
    assert_not_equal @table.token, @restaurant.tables.create!(label: "Table 2").token
  end

  test "ticket_number est séquentiel par jour et par restaurant" do
    first = @restaurant.orders.create!(table: @table)
    second = @restaurant.orders.create!(table: @table)
    assert_equal 1, first.ticket_number
    assert_equal 2, second.ticket_number

    other = Restaurant.create!(name: "Autre", slug: "autre")
    other_table = other.tables.create!(label: "Table 1")
    assert_equal 1, other.orders.create!(table: other_table).ticket_number
  end

  test "la séquence journalière redémarre à 1 le lendemain" do
    @restaurant.orders.create!(table: @table, ticket_date: Date.yesterday)
    order = @restaurant.orders.create!(table: @table, ticket_date: Date.current)
    assert_equal 1, order.ticket_number
  end

  test "transition horodatée avec événement" do
    order = @restaurant.orders.create!(table: @table)
    order.transition_to!("preparing", actor: "staff")
    order.transition_to!("ready", actor: "staff")
    assert_equal "ready", order.reload.status
    assert_equal %w[preparing ready], order.order_events.map(&:to_status)
    assert_equal "received", order.order_events.first.from_status
  end

  test "les tours et lignes snapshot se rattachent à la commande" do
    order = @restaurant.orders.create!(table: @table)
    round1 = order.order_rounds.create!
    round2 = order.order_rounds.create!
    round1.order_items.create!(menu_item: @item, name_snapshot: "Kebab", unit_price_cents: 850, qty: 2,
      station: "cuisine", options_snapshot: [ { name: "XXL", price_delta_cents: 250 } ])

    assert_equal [ 1, 2 ], [ round1.round_number, round2.round_number ]
    item = round1.order_items.first
    assert_equal 2, item.qty
    assert_equal 1700, item.total_cents
  end

  test "la note est limitée à 140 caractères" do
    order = @restaurant.orders.create!(table: @table)
    round = order.order_rounds.create!
    item = round.order_items.new(menu_item: @item, name_snapshot: "Kebab", unit_price_cents: 850, qty: 1,
      note: "a" * 141)
    assert_not item.valid?
  end
end
