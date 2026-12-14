require "test_helper"

class OrderRoundTest < ActiveSupport::TestCase
  setup do
    @restaurant = Restaurant.create!(name: "Test Resto", slug: "test-rounds")
    @table = @restaurant.tables.create!(label: "Table 1")
    @category = @restaurant.categories.create!(name: "Kebabs")
    @item = @restaurant.menu_items.create!(category: @category, name: "Kebab", price_cents: 850)
    @order = @restaurant.orders.create!(table: @table)
  end

  test "numérote les tours d'une même commande de 1 à n" do
    rounds = 3.times.map { @order.order_rounds.create! }
    assert_equal [ 1, 2, 3 ], rounds.map(&:round_number)
  end

  test "numérotation unique par commande" do
    @order.order_rounds.create!
    @order.order_rounds.create!(round_number: 2)
    doublon = @order.order_rounds.new(round_number: 2)
    assert_not doublon.valid?
  end

  test "un numéro de tour automatique ignore le numéro 1 explicite" do
    @order.order_rounds.create!
    doublon = @order.order_rounds.new(round_number: 1)

    assert doublon.valid?
    assert_equal 2, doublon.round_number
  end

  test "un numéro de tour explicite > 1 est conservé" do
    round = @order.order_rounds.create!(round_number: 5)
    assert_equal 5, round.round_number
  end

  test "un tour sans commande associée reste invalide mais reçoit un numéro par défaut" do
    orphelin = OrderRound.new

    assert_not orphelin.valid?
    assert_equal 1, orphelin.round_number
  end

  test "ligne de commande : snapshot, quantité et total" do
    round = @order.order_rounds.create!
    item = round.order_items.create!(menu_item: @item, name_snapshot: "Kebab", unit_price_cents: 850, qty: 3,
      options_snapshot: [ { name: "XXL", price_delta_cents: 250 } ])

    assert_equal 2550, item.total_cents
    assert_equal "cuisine", item.station
    assert_equal 1, item.options_snapshot.size
  end

  test "refuse une quantité nulle ou négative" do
    round = @order.order_rounds.create!
    assert_not round.order_items.new(menu_item: @item, name_snapshot: "Kebab", unit_price_cents: 850, qty: 0).valid?
    assert_not round.order_items.new(menu_item: @item, name_snapshot: "Kebab", unit_price_cents: 850, qty: -1).valid?
  end

  test "refuse un prix unitaire négatif et un nom vide" do
    round = @order.order_rounds.create!
    assert_not round.order_items.new(menu_item: @item, name_snapshot: "Kebab", unit_price_cents: -1).valid?
    assert_not round.order_items.new(menu_item: @item, name_snapshot: "", unit_price_cents: 850).valid?
  end

  test "note acceptée jusqu'à 140 caractères inclus" do
    round = @order.order_rounds.create!
    item = round.order_items.new(menu_item: @item, name_snapshot: "Kebab", unit_price_cents: 850, qty: 1,
      note: "a" * 140)
    assert item.valid?
  end

  test "la suppression d'un tour supprime ses lignes" do
    round = @order.order_rounds.create!
    round.order_items.create!(menu_item: @item, name_snapshot: "Kebab", unit_price_cents: 850, qty: 1)

    assert_difference -> { OrderItem.count } => -1 do
      round.destroy!
    end
  end
end
