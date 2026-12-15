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

  test "le token généré porte au moins 128 bits d'entropie" do
    table = @restaurant.tables.create!(label: "Table 1")

    assert_operator Base64.urlsafe_decode64(table.token).bytesize * 8, :>=, 128
  end

  test "les tokens générés sont uniques" do
    tokens = 30.times.map { |i| @restaurant.tables.create!(label: "Table #{i}").token }

    assert_equal tokens.size, tokens.uniq.size
  end

  test "le token ne change pas quand on modifie le libellé" do
    table = @restaurant.tables.create!(label: "Table 1")
    token = table.token

    table.update!(label: "Terrasse 1")

    assert_equal token, table.reload.token
    assert_equal "Terrasse 1", table.label
  end

  test "le token ne change pas quand on active ou désactive la table" do
    table = @restaurant.tables.create!(label: "Table 1", active: true)
    token = table.token

    table.update!(active: false)
    table.reload.update!(active: true)

    assert_equal token, table.reload.token
  end

  test "le token est en lecture seule après création" do
    table = @restaurant.tables.create!(label: "Table 1")
    token = table.token

    table.token = "token-forge-par-l-admin"

    assert_not table.save
    assert_equal token, table.reload.token
  end

  test "scan_path renvoie l'URL stable /r/:slug/t/:token" do
    table = @restaurant.tables.create!(label: "Table 1")

    assert_equal "/r/test-table/t/#{table.token}", table.scan_path
  end

  test "le libellé est obligatoire" do
    table = @restaurant.tables.new(label: "  ")

    assert_not table.valid?
    assert_includes table.errors[:label], "doit être rempli(e)"
  end
end
