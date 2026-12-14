require "test_helper"

class TableTest < ActiveSupport::TestCase
  setup do
    @restaurant = Restaurant.create!(name: "Test Resto", slug: "test-table")
  end

  test "libellé unique par restaurant" do
    @restaurant.tables.create!(label: "Table 1")
    assert_not @restaurant.tables.new(label: "Table 1").valid?

    autre = Restaurant.create!(name: "Autre", slug: "autre-table")
    assert autre.tables.new(label: "Table 1").valid?
  end

  test "label_for_customer renvoie le libellé" do
    table = @restaurant.tables.create!(label: "Table 7")
    assert_equal "Table 7", table.label_for_customer
  end

  test "scope active exclut les tables désactivées" do
    active = @restaurant.tables.create!(label: "Table 1", active: true)
    @restaurant.tables.create!(label: "Table 2", active: false)

    assert_equal [ active ], @restaurant.tables.active.to_a
  end

  test "un token explicite est conservé" do
    table = @restaurant.tables.create!(label: "Table 1", token: "token-impose-1234567890")
    assert_equal "token-impose-1234567890", table.reload.token
  end

  test "refuse la suppression d'une table qui porte des commandes" do
    table = @restaurant.tables.create!(label: "Table 1")
    @restaurant.orders.create!(table: table)

    assert_not table.destroy
    assert Table.exists?(table.id)
  end
end
