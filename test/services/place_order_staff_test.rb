require "test_helper"

# F26 — pipeline partagé : une commande saisie par le staff suit exactement le même
# parcours qu'une commande QR (statut received, même compteur journalier, snapshots),
# avec un acteur distinct (`staff`) et un rate-limit adapté (pas la limite client 1/5 s/table).
class PlaceOrderStaffTest < ActiveSupport::TestCase
  setup do
    @restaurant = Restaurant.create!(name: "Kebab du Coin", slug: "staff-order-resto")
    @table = @restaurant.tables.create!(label: "Table 1")
    @other_table = @restaurant.tables.create!(label: "Table 2")
    @category = @restaurant.categories.create!(name: "Kebabs", position: 0)

    @kebab = @restaurant.menu_items.create!(category: @category, name: "Kebab classique", price_cents: 850, station: "cuisine")
    @taille = @kebab.option_groups.create!(name: "Taille", required: true, min_sel: 1, max_sel: 1, position: 0)
    @normal = @taille.options.create!(name: "Normal", price_delta_cents: 0, position: 0)
    @xxl = @taille.options.create!(name: "XXL", price_delta_cents: 250, position: 1)
    @epuise = @restaurant.menu_items.create!(category: @category, name: "Kebab épuisé", price_cents: 900, available: false)
    @eau = @restaurant.menu_items.create!(category: @category, name: "Eau minérale", price_cents: 200, station: "bar")
  end

  def staff_items
    [ { "menu_item_id" => @kebab.id, "qty" => 2, "option_ids" => [ @xxl.id ], "note" => "Sans oignons" } ]
  end

  def place(table: @table, items: staff_items, key: nil, actor: "staff")
    PlaceOrder.new(table: table, items: items, idempotency_key: key, actor: actor).call
  end

  def client_items
    [ { "menu_item_id" => @eau.id, "qty" => 1 } ]
  end

  test "acteur staff : commande received complète avec event initial acteur staff" do
    result = place

    assert result.success?, result.error
    order = result.order
    assert_equal "received", order.status
    assert_equal 1, order.ticket_number
    assert_equal 1, order.order_rounds.count
    assert_equal 1, order.order_rounds.first.round_number

    item = order.order_rounds.first.order_items.first
    assert_equal "Kebab classique", item.name_snapshot
    assert_equal 1100, item.unit_price_cents
    assert_equal 2, item.qty
    assert_equal "Sans oignons", item.note
    assert_equal [ { "group_name" => "Taille", "name" => "XXL", "price_delta_cents" => 250 } ],
      item.options_snapshot

    event = order.order_events.first
    assert_nil event.from_status
    assert_equal "received", event.to_status
    assert_equal "staff", event.actor
  end

  test "le compteur journalier est partagé entre commandes QR (client) et staff" do
    first = place(actor: "client", items: client_items)
    assert first.success?, first.error
    assert_equal 1, first.order.ticket_number

    second = place(table: @other_table, actor: "staff")
    assert second.success?, second.error
    assert_equal 2, second.order.ticket_number
    assert_equal "client", first.order.order_events.first.actor
    assert_equal "staff", second.order.order_events.first.actor
  end

  test "un prix falsifié dans la charge staff est ignoré : le prix base fait foi" do
    result = place(items: [ {
      "menu_item_id" => @kebab.id, "qty" => 1, "option_ids" => [ @normal.id ],
      "price_cents" => 1, "unit_price_cents" => 1, "total_cents" => 0
    } ])

    assert result.success?, result.error
    assert_equal 850, result.order.order_rounds.first.order_items.first.unit_price_cents
  end

  test "rejette un plat indisponible, une table inactive et un plat d'un autre restaurant" do
    assert_no_difference("Order.count") do
      result = place(items: [ { "menu_item_id" => @epuise.id, "qty" => 1 } ])
      assert_not result.success?
      assert_match(/disponible/, result.error)
    end

    @table.update!(active: false)
    assert_no_difference("Order.count") do
      result = place
      assert_not result.success?
      assert_match(/table/i, result.error)
    end
    @table.update!(active: true)

    autre = Restaurant.create!(name: "Autre", slug: "staff-order-autre")
    autre_categorie = autre.categories.create!(name: "Plats")
    plat_autre = autre.menu_items.create!(category: autre_categorie, name: "Sandwich", price_cents: 500)

    assert_no_difference("Order.count") do
      result = place(items: [ { "menu_item_id" => plat_autre.id, "qty" => 1 } ])
      assert_not result.success?
      assert_match(/introuvable/, result.error)
    end
  end

  test "staff : deux commandes successives sur la même table à moins de 5 s sont acceptées" do
    first = place
    second = place

    assert first.success?, first.error
    assert second.success?, second.error
    assert_equal [ 1, 2 ], Order.order(:ticket_number).pluck(:ticket_number)
  end

  test "le rate-limit client 1 commande / 5 s / table reste appliqué aux commandes QR" do
    first = place(actor: "client", items: client_items)
    assert first.success?, first.error

    second = place(actor: "client", items: client_items)
    assert_not second.success?
    assert second.rate_limited?
  end

  test "une commande staff sur une table ne bloque pas une commande QR du client dans les 5 s" do
    assert place.success?

    result = place(actor: "client", items: client_items)
    assert result.success?, result.error
  end

  test "rafale au-delà du seuil staff dans la minute ⇒ refus rate-limité, sans création" do
    PlaceOrder::STAFF_RATE_LIMIT_MAX.times do
      order = @restaurant.orders.create!(table: @table, status: "received")
      order.order_events.create!(from_status: nil, to_status: "received", actor: "staff")
    end

    assert_no_difference("Order.count") do
      result = place(key: "rafale-au-dela")
      assert_not result.success?
      assert result.rate_limited?
      assert_match(/patienter/, result.error)
    end
  end

  test "le seuil staff est scopé par restaurant" do
    PlaceOrder::STAFF_RATE_LIMIT_MAX.times do
      order = @restaurant.orders.create!(table: @table, status: "received")
      order.order_events.create!(from_status: nil, to_status: "received", actor: "staff")
    end

    autre = Restaurant.create!(name: "Autre", slug: "staff-order-autre")
    autre_table = autre.tables.create!(label: "Table 1")
    autre_categorie = autre.categories.create!(name: "Plats")
    autre_plat = autre.menu_items.create!(category: autre_categorie, name: "Sandwich", price_cents: 500)

    result = place(table: autre_table, items: [ { "menu_item_id" => autre_plat.id, "qty" => 1 } ])
    assert result.success?, result.error
  end

  test "le rate-limit staff expire après la fenêtre d'une minute" do
    PlaceOrder::STAFF_RATE_LIMIT_MAX.times do
      order = @restaurant.orders.create!(table: @table, status: "received")
      order.order_events.create!(from_status: nil, to_status: "received", actor: "staff")
    end

    travel PlaceOrder::STAFF_RATE_LIMIT_WINDOW + 1.second do
      result = place
      assert result.success?, result.error
    end
  end

  test "une rafale de commandes QR (client) n'est pas comptée dans le quota staff" do
    PlaceOrder::STAFF_RATE_LIMIT_MAX.times do
      order = @restaurant.orders.create!(table: @table, status: "received")
      order.order_events.create!(from_status: nil, to_status: "received", actor: "client")
    end

    result = place
    assert result.success?, result.error
  end

  test "idempotence staff : même clé ⇒ commande déjà créée réutilisée, pas de doublon" do
    first = place(key: "cle-staff-idem")
    assert first.success?, first.error

    assert_no_difference("Order.count") do
      second = place(key: "cle-staff-idem")
      assert second.success?
      assert second.reused?
      assert_equal first.order.id, second.order.id
    end
  end

  test "acteur inconnu refusé" do
    assert_raises(ArgumentError) do
      PlaceOrder.new(table: @table, items: staff_items, actor: "robot")
    end
  end
end
