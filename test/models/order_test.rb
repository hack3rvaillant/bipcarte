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

  test "ticket_label est formaté sur 3 chiffres" do
    order = @restaurant.orders.create!(table: @table)
    assert_equal "#001", order.ticket_label
  end

  test "scope active exclut les commandes servies" do
    recue = @restaurant.orders.create!(table: @table)
    prete = @restaurant.orders.create!(table: @table)
    prete.transition_to!("preparing", actor: "staff")
    prete.transition_to!("ready", actor: "staff")
    servie = @restaurant.orders.create!(table: @table)
    servie.transition_to!("preparing", actor: "staff")
    servie.transition_to!("ready", actor: "staff")
    servie.transition_to!("served", actor: "staff")

    assert_equal [ recue.id, prete.id ].sort, @restaurant.orders.active.pluck(:id).sort
  end

  test "scope ready_for_display retient uniquement les commandes prêtes du jour" do
    prete = @restaurant.orders.create!(table: @table)
    prete.transition_to!("preparing", actor: "staff")
    prete.transition_to!("ready", actor: "staff")

    recue = @restaurant.orders.create!(table: @table)
    en_preparation = @restaurant.orders.create!(table: @table)
    en_preparation.transition_to!("preparing", actor: "staff")
    servie = @restaurant.orders.create!(table: @table)
    servie.transition_to!("preparing", actor: "staff")
    servie.transition_to!("ready", actor: "staff")
    servie.transition_to!("served", actor: "staff")
    hier = @restaurant.orders.create!(table: @table, ticket_date: Date.yesterday, ticket_number: 50)
    hier.transition_to!("preparing", actor: "staff")
    hier.transition_to!("ready", actor: "staff")

    assert_equal [ prete.id ], @restaurant.orders.ready_for_display.pluck(:id)
    [ recue, en_preparation, servie, hier ].each do |exclue|
      assert_not_includes @restaurant.orders.ready_for_display.pluck(:id), exclue.id
    end
  end

  test "scope for_day filtre sur ticket_date" do
    today = @restaurant.orders.create!(table: @table)
    @restaurant.orders.create!(table: @table, ticket_date: Date.yesterday)

    assert_equal [ today ], @restaurant.orders.for_day.to_a
  end

  test "scope newest_first trie la plus récente en tête" do
    ancienne = @restaurant.orders.create!(table: @table)
    recente = @restaurant.orders.create!(table: @table)

    assert_equal [ recente.id, ancienne.id ], @restaurant.orders.for_day.newest_first.pluck(:id)
  end

  test "table_label expose le libellé de la table et retombe sur À emporter s'il est vide" do
    assert_equal "Table 1", @restaurant.orders.create!(table: @table).table_label

    order_sans_libelle = Order.new(table: Table.new(label: " "))
    assert_equal I18n.t("bipcarte.orders.takeaway"), order_sans_libelle.table_label
    assert_equal "À emporter", order_sans_libelle.table_label
  end

  test "status_label traduit les statuts en français" do
    order = @restaurant.orders.create!(table: @table)
    assert_equal I18n.t("bipcarte.orders.statuses.received"), order.status_label
    assert_equal "Reçue", order.status_label
    order.transition_to!("preparing", actor: "staff")
    assert_equal "En préparation", order.status_label
    order.transition_to!("ready", actor: "staff")
    assert_equal "Prête", order.status_label
  end

  test "refuse un statut inconnu et un numéro de ticket nul" do
    assert_not @restaurant.orders.new(table: @table, status: "perdue").valid?
    assert_not @restaurant.orders.new(table: @table, ticket_number: 0).valid?
  end

  test "l'index unique protège la séquence journalière en cas de collision" do
    first = @restaurant.orders.create!(table: @table)
    doublon = @restaurant.orders.new(table: @table, ticket_number: first.ticket_number, ticket_date: first.ticket_date)

    assert_not doublon.valid?
    assert_raises(ActiveRecord::RecordNotUnique) do
      Order.insert_all!([ { restaurant_id: @restaurant.id, table_id: @table.id,
        ticket_number: first.ticket_number, ticket_date: first.ticket_date, status: "received",
        created_at: Time.current, updated_at: Time.current } ])
    end
  end
end
