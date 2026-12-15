require "test_helper"

# F07 — commande en plusieurs fois : un ajout crée un nouveau tour (round_number +1)
# rattaché à la MÊME commande (même ticket), en réutilisant le service T-08
# (recalcul serveur, validation, idempotence et rate-limit 1 commande / 5 s / table).
class PlaceOrderRoundTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup do
    @restaurant = Restaurant.create!(name: "Kebab du Coin", slug: "place-round-resto")
    @table = @restaurant.tables.create!(label: "Table 1")
    @other_table = @restaurant.tables.create!(label: "Table 2")
    @category = @restaurant.categories.create!(name: "Kebabs", position: 0)

    @kebab = @restaurant.menu_items.create!(category: @category, name: "Kebab classique", price_cents: 850, station: "cuisine")
    @taille = @kebab.option_groups.create!(name: "Taille", required: true, min_sel: 1, max_sel: 1, position: 0)
    @normal = @taille.options.create!(name: "Normal", price_delta_cents: 0, position: 0)
    @xxl = @taille.options.create!(name: "XXL", price_delta_cents: 250, position: 1)
    @eau = @restaurant.menu_items.create!(category: @category, name: "Eau minérale", price_cents: 200, station: "bar")
    @epuise = @restaurant.menu_items.create!(category: @category, name: "Kebab épuisé", price_cents: 900,
      station: "cuisine", available: false)
  end

  def place_order(key: nil)
    PlaceOrder.new(
      table: @table,
      items: [ { "menu_item_id" => @kebab.id, "qty" => 1, "option_ids" => [ @normal.id ] } ],
      idempotency_key: key
    ).call.order
  end

  def add_round(order:, items: :default, key: nil)
    if items == :default
      items = [ { "menu_item_id" => @kebab.id, "qty" => 2, "option_ids" => [ @xxl.id ],
                  "note" => "Bien cuit" } ]
    end
    PlaceOrder.new(table: order.table, order: order, items: items, idempotency_key: key).call
  end

  test "ajoute un tour 2 sur la même commande, même ticket, tours précédents intacts" do
    order = place_order
    travel 6.seconds do
      result = add_round(order: order)

      assert result.success?, result.error
      assert_equal order.id, result.order.id
      assert_equal 2, result.round.round_number
    end

    order.reload
    assert_equal 1, Order.count
    assert_equal 1, order.ticket_number
    assert_equal [ 1, 2 ], order.order_rounds.order(:round_number).pluck(:round_number)

    premier = order.order_rounds.find_by!(round_number: 1)
    assert_equal 1, premier.order_items.count
    assert_equal 1, premier.order_items.first.qty
    assert_equal [ { "group_name" => "Taille", "name" => "Normal", "price_delta_cents" => 0 } ],
                 premier.order_items.first.options_snapshot

    second = order.order_rounds.find_by!(round_number: 2)
    item = second.order_items.sole
    assert_equal "Kebab classique", item.name_snapshot
    assert_equal 1100, item.unit_price_cents
    assert_equal 2, item.qty
    assert_equal "Bien cuit", item.note
    assert_equal [ { "group_name" => "Taille", "name" => "XXL", "price_delta_cents" => 250 } ],
                 item.options_snapshot
  end

  test "un troisième ajout crée le tour 3 sans toucher aux tours 1 et 2" do
    order = place_order
    travel 6.seconds do
      assert add_round(order: order).success?
    end
    travel 12.seconds do
      result = add_round(order: order, items: [ { "menu_item_id" => @eau.id, "qty" => 1 } ])
      assert result.success?, result.error
      assert_equal 3, result.round.round_number
    end

    assert_equal [ 1, 2, 3 ], order.order_rounds.order(:round_number).pluck(:round_number)
    assert_equal [ "Kebab classique" ], order.order_rounds.find_by!(round_number: 1).order_items.map(&:name_snapshot)
    assert_equal [ "Eau minérale" ], order.order_rounds.find_by!(round_number: 3).order_items.map(&:name_snapshot)
  end

  test "les prix du tour ajouté sont recalculés côté serveur" do
    order = place_order
    travel 6.seconds do
      result = add_round(order: order, items: [ {
        "menu_item_id" => @kebab.id, "qty" => 1, "option_ids" => [ @xxl.id ],
        "price_cents" => 1, "unit_price_cents" => 1, "total_cents" => 0
      } ])

      assert result.success?, result.error
      assert_equal 1100, result.round.order_items.sole.unit_price_cents
    end
  end

  test "rejette les mêmes cas invalides que T-08 sans créer de tour" do
    order = place_order
    travel 6.seconds do
      assert_no_difference -> { OrderRound.count } do
        assert_not add_round(order: order, items: []).success?
        assert_not add_round(order: order, items: [ { "menu_item_id" => @epuise.id, "qty" => 1 } ]).success?
        assert_not add_round(order: order, items: [ { "menu_item_id" => @eau.id, "qty" => 0 } ]).success?
        assert_not add_round(order: order, items: [ { "menu_item_id" => @kebab.id, "qty" => 1,
          "option_ids" => [ 999_999 ] } ]).success?
        assert_not add_round(order: order, items: [ { "menu_item_id" => @eau.id, "qty" => 1,
          "note" => "a" * 141 } ]).success?
        assert_not add_round(order: order, items: [ { "menu_item_id" => @eau.id, "qty" => 1,
          "note" => "a\u0000b" } ]).success?
      end
    end
    assert_equal 1, order.order_rounds.count
  end

  test "rejette l'ajout sur une commande qui n'appartient pas à la table" do
    order = place_order
    result = PlaceOrder.new(table: @other_table, order: order,
      items: [ { "menu_item_id" => @eau.id, "qty" => 1 } ]).call

    assert_not result.success?
    assert_equal 1, order.order_rounds.count
  end

  test "idempotence : deux ajouts avec la même clé créent un seul tour" do
    order = place_order
    travel 6.seconds do
      first = add_round(order: order, key: "cle-tour-1")
      second = add_round(order: order, key: "cle-tour-1")

      assert first.success?, first.error
      assert second.success?, second.error
      assert second.reused?
      assert_equal first.round.id, second.round.id
      assert_equal 2, second.round.round_number
    end
    assert_equal [ 1, 2 ], order.order_rounds.order(:round_number).pluck(:round_number)
  end

  test "idempotence : une clé trop longue est refusée" do
    order = place_order
    travel 6.seconds do
      result = add_round(order: order, key: "k" * 129)
      assert_not result.success?
    end
    assert_equal 1, order.order_rounds.count
  end

  test "rate-limit : le quota 1 commande / 5 s / table vaut aussi pour l'ajout de tour" do
    order = place_order
    # La commande vient d'être créée sur la table : un ajout immédiat est refusé.
    assert add_round(order: order, items: [ { "menu_item_id" => @eau.id, "qty" => 1 } ]).rate_limited?
    assert_equal 1, order.order_rounds.count

    travel 6.seconds do
      assert add_round(order: order).success?
      # Un second ajout dans la même fenêtre de 5 s est refusé.
      assert add_round(order: order, items: [ { "menu_item_id" => @eau.id, "qty" => 1 } ]).rate_limited?
      assert_equal 2, order.order_rounds.count
    end
  end

  test "les tours ajoutés par un client à une commande créée par le staff restent rate-limités" do
    order = PlaceOrder.new(
      table: @table,
      items: [ { "menu_item_id" => @kebab.id, "qty" => 1, "option_ids" => [ @normal.id ] } ],
      actor: "staff"
    ).call.order
    order.update_column(:created_at, 10.seconds.ago)
    order.order_rounds.update_all(created_at: 10.seconds.ago)

    travel 6.seconds do
      first = add_round(order: order, items: [ { "menu_item_id" => @eau.id, "qty" => 1 } ])
      assert first.success?, first.error

      second = add_round(order: order, items: [ { "menu_item_id" => @eau.id, "qty" => 1 } ])
      assert second.rate_limited?
      assert_equal 2, order.order_rounds.count
    end
  end

  test "une commande servie refuse l'ajout de tour" do
    order = place_order
    order.transition_to!("preparing", actor: "staff")
    order.transition_to!("ready", actor: "staff")
    order.transition_to!("served", actor: "staff")
    travel 6.seconds do
      result = add_round(order: order)
      assert_not result.success?
      assert_match(/terminée/, result.error)
    end
    assert_equal 1, order.order_rounds.count
  end

  test "un nouveau tour sur une commande Prête ou En préparation la repasse Reçue avec un événement client" do
    order = place_order
    order.transition_to!("preparing", actor: "staff")
    travel 6.seconds do
      result = add_round(order: order)
      assert result.success?, result.error
    end

    order.reload
    assert_equal "received", order.status
    event = order.order_events.order(:id).last
    assert_equal "preparing", event.from_status
    assert_equal "received", event.to_status
    assert_equal "client", event.actor
  end

  test "un nouveau tour sur une commande déjà Reçue ne crée pas d'événement supplémentaire" do
    order = place_order
    travel 6.seconds do
      assert add_round(order: order).success?
    end

    order.reload
    assert_equal "received", order.status
    assert_equal 1, order.order_events.count
  end

  test "l'ajout d'un tour enfile un broadcast pour le KDS et le suivi" do
    order = place_order
    clear_enqueued_jobs
    travel 6.seconds do
      assert_enqueued_jobs 1, only: OrderBroadcastJob do
        assert add_round(order: order).success?
      end
    end
  end

  test "un conflit d'unicité transitoire sur l'ajout de tour est retenté" do
    order = place_order
    travel 6.seconds do
      service = PlaceOrder.new(table: order.table, order: order,
        items: [ { "menu_item_id" => @eau.id, "qty" => 1 } ], idempotency_key: "cle-retry")
      original = service.method(:persist_round)
      calls = 0
      service.define_singleton_method(:persist_round) do |cart|
        calls += 1
        raise ActiveRecord::RecordNotUnique, "doublon transitoire" if calls == 1

        original.call(cart)
      end

      result = service.call
      assert result.success?, result.error
      assert_equal 2, calls
      assert_equal 2, result.round.round_number
    end
  end

  test "un conflit d'unicité persistant sur l'ajout de tour est relancé après 3 tentatives" do
    order = place_order
    travel 6.seconds do
      service = PlaceOrder.new(table: order.table, order: order,
        items: [ { "menu_item_id" => @eau.id, "qty" => 1 } ], idempotency_key: "cle-erreur")
      service.define_singleton_method(:persist_round) { |_cart| raise ActiveRecord::RecordNotUnique, "doublon" }

      assert_raises(ActiveRecord::RecordNotUnique) { service.call }
    end
    assert_equal 1, order.order_rounds.count
  end

  test "tour créé entre la vérification et le verrou : le verrou retrouve le tour et renvoie reused" do
    order = place_order
    travel 6.seconds do
      existing = order.order_rounds.create!(idempotency_key: "cle-sous-verrou")
      service = PlaceOrder.new(table: order.table, order: order,
        items: [ { "menu_item_id" => @eau.id, "qty" => 1 } ], idempotency_key: "cle-sous-verrou")
      # Simule la course : la pré-vérification hors verrou ne voit rien, le verrou retrouve le tour.
      service.define_singleton_method(:idempotent_record) { nil }

      result = service.call

      assert result.reused?
      assert_equal existing.id, result.round.id
    end
  end

  test "un conflit d'unicité sur la clé d'idempotence renvoie le tour déjà créé" do
    order = place_order
    travel 6.seconds do
      service = PlaceOrder.new(table: order.table, order: order,
        items: [ { "menu_item_id" => @eau.id, "qty" => 1 } ], idempotency_key: "cle-course")
      service.define_singleton_method(:persist_round) do |_cart|
        order.order_rounds.create!(idempotency_key: "cle-course")
        raise ActiveRecord::RecordNotUnique, "doublon"
      end

      result = service.call
      assert result.success?, result.error
      assert result.reused?
      assert_equal "cle-course", result.round.idempotency_key
      assert_equal 2, result.round.round_number
    end
  end
end
