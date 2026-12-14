require "test_helper"

# Backpressure F06/F07 : le rate-limit 1 commande / 5 s / table doit tenir en multi-process.
# Le verrou de ligne sur la table (SELECT ... FOR UPDATE) sérialise le check et la création.
class PlaceOrderConcurrencyTest < ActiveSupport::TestCase
  # Ces threads ont besoin de vraies transactions indépendantes : pas de transaction
  # de test englobante (sinon les deux threads ne verraient pas le commit de l'autre).
  self.use_transactional_tests = false

  # Pas de fixtures ici : elles sont rechargées avant chaque test et supprimeraient les
  # lignes créées par les threads, laissant des FK orphelines. Chaque test crée et
  # supprime son propre restaurant.
  def setup_fixtures; end
  def teardown_fixtures; end

  setup do
    @slug = "place-order-concurrency-#{SecureRandom.hex(4)}"
    @restaurant = Restaurant.create!(name: "Concurrence", slug: @slug)
    @table = @restaurant.tables.create!(label: "Table 1")
    @category = @restaurant.categories.create!(name: "Boissons", position: 0)
    @eau = @restaurant.menu_items.create!(category: @category, name: "Eau minérale", price_cents: 200,
      station: "bar")
  end

  teardown do
    Restaurant.find_by(slug: @slug)&.destroy!
  end

  test "une création concurrente non commitée est vue après le verrou : une seule commande" do
    inserted = Queue.new
    release = Queue.new
    contender_pid = Queue.new

    holder = Thread.new do
      ActiveRecord::Base.connection_pool.with_connection do
        Order.transaction do
          # Numéro de ticket volontairement élevé : sans verrou, le concurrent obtiendrait
          # 51 et créerait une seconde commande (l'index unique du ticket ne masque pas la course).
          @table.orders.create!(restaurant: @restaurant, status: "received", ticket_number: 50)
          inserted << :done
          release.pop
        end
      end
    end

    inserted.pop

    contender = Thread.new do
      ActiveRecord::Base.connection_pool.with_connection do |connection|
        contender_pid << connection.select_value("SELECT pg_backend_pid()")
        PlaceOrder.new(
          table: @table,
          items: [ { "menu_item_id" => @eau.id, "qty" => 1 } ],
          idempotency_key: "cle-concurrente"
        ).call
      end
    end

    # Attend que le concurrent soit effectivement bloqué sur le verrou de ligne (pg_locks),
    # plutôt qu'un pari sur l'ordonnancement ; timeout de sécurité pour ne jamais figer la CI.
    wait_until_blocked(contender_pid.pop)
    release << :go
    holder.join
    result = contender.value

    assert result.rate_limited?, "attendu rate_limited, obtenu : #{result.error.inspect}"
    assert_equal 1, @table.orders.count
  end

  test "deux commandes simultanées avec la même clé : une seule commande, même réponse" do
    go = Queue.new
    results = Array.new(2)

    threads = 2.times.map do |index|
      Thread.new do
        ActiveRecord::Base.connection_pool.with_connection do
          go.pop
          results[index] = PlaceOrder.new(
            table: @table,
            items: [ { "menu_item_id" => @eau.id, "qty" => 1 } ],
            idempotency_key: "cle-concurrente-identique"
          ).call
        end
      end
    end

    2.times { go << :go }
    threads.each(&:join)

    assert results.all?(&:success?), results.map(&:error).compact.join(", ")
    assert_equal 1, results.map { |result| result.order.id }.uniq.size
    assert_equal 1, @table.orders.count
    assert_equal 1, OrderEvent.where(order_id: @table.orders.first.id).count
  end

  # F28 : le plat était disponible au début de l'envoi (panier construit) puis passe
  # épuisé avant l'insertion. La revérification sous verrou de ligne du plat refuse la
  # commande : aucun Order / OrderRound / OrderItem / OrderEvent n'est créé.
  test "un plat passé épuisé pendant l'envoi est refusé sous verrou, sans aucune commande" do
    inserted = Queue.new
    release = Queue.new
    contender_pid = Queue.new

    holder = Thread.new do
      ActiveRecord::Base.connection_pool.with_connection do
        MenuItem.transaction do
          @eau.update!(available: false)
          inserted << :done
          release.pop
        end
      end
    end

    inserted.pop

    contender = Thread.new do
      ActiveRecord::Base.connection_pool.with_connection do |connection|
        contender_pid << connection.select_value("SELECT pg_backend_pid()")
        PlaceOrder.new(
          table: @table,
          items: [ { "menu_item_id" => @eau.id, "qty" => 1 } ],
          idempotency_key: "cle-epuise-en-vol"
        ).call
      end
    end

    # Le concurrent lit le plat (ancienne version disponible), puis bloque sur le
    # verrou de ligne pris par holder avant d'insérer.
    wait_until_blocked(contender_pid.pop)
    release << :go
    holder.join
    result = contender.value

    assert_not result.success?, "la commande aurait dû être refusée : plat épuisé"
    assert_match(/plus disponible/, result.error)
    assert_equal 0, @table.orders.count
    assert_equal 0, OrderRound.count
    assert_equal 0, OrderItem.count
    assert_equal "Eau minérale", @eau.reload.name
    assert_not @eau.available
  end

  # Backpressure F28/F06 : deux envois concurrents avec la même clé — le second, bloqué
  # sur le verrou de table, retrouve la commande créée sous le verrou (rejeu idempotent).
  test "idempotence sous verrou : le concurrent bloqué récupère la commande existante" do
    inserted = Queue.new
    release = Queue.new
    contender_pid = Queue.new

    holder = Thread.new do
      ActiveRecord::Base.connection_pool.with_connection do
        Order.transaction do
          @table.lock!
          @table.orders.create!(restaurant: @restaurant, status: "received",
                                idempotency_key: "cle-sous-verrou")
          inserted << :done
          release.pop
        end
      end
    end

    inserted.pop

    contender = Thread.new do
      ActiveRecord::Base.connection_pool.with_connection do |connection|
        contender_pid << connection.select_value("SELECT pg_backend_pid()")
        PlaceOrder.new(
          table: @table,
          items: [ { "menu_item_id" => @eau.id, "qty" => 1 } ],
          idempotency_key: "cle-sous-verrou"
        ).call
      end
    end

    wait_until_blocked(contender_pid.pop)
    release << :go
    holder.join
    result = contender.value

    assert result.success?, result.error
    assert result.reused?
    assert_equal 1, @table.orders.count
  end

  # F28 (revue Inès, conseil) : deux commandes concurrentes sur des tables différentes
  # partageant les mêmes plats dans un ordre de panier inversé — le verrouillage des
  # plats par id croissant (verify_availability!) évite tout deadlock : les deux
  # commandes aboutissent.
  test "deux commandes concurrentes sur deux tables, paniers à plats communs inversés : pas de deadlock" do
    autre_table = @restaurant.tables.create!(label: "Table 2")
    frites = @restaurant.menu_items.create!(category: @category, name: "Frites", price_cents: 350,
      station: "cuisine")
    go = Queue.new
    results = Array.new(2)

    configurations = [
      [ @table, [ { "menu_item_id" => @eau.id, "qty" => 1 },
                  { "menu_item_id" => frites.id, "qty" => 1 } ], "cle-table-1" ],
      [ autre_table, [ { "menu_item_id" => frites.id, "qty" => 1 },
                       { "menu_item_id" => @eau.id, "qty" => 1 } ], "cle-table-2" ]
    ]

    threads = configurations.each_with_index.map do |(table, items, cle), index|
      Thread.new do
        ActiveRecord::Base.connection_pool.with_connection do
          go.pop
          results[index] = PlaceOrder.new(table: table, items: items, idempotency_key: cle).call
        end
      end
    end

    2.times { go << :go }
    threads.each(&:join)

    assert results.all?(&:success?), results.map(&:error).compact.join(", ")
    assert_equal 1, @table.orders.count
    assert_equal 1, autre_table.orders.count
    assert_equal 4, OrderItem.count
  end

  test "deux ajouts de tour simultanés avec la même clé : un seul tour, même réponse" do
    order = @restaurant.orders.create!(table: @table, status: "received")
    round = order.order_rounds.create!
    # Premier tour hors fenêtre de rate-limit (le quota est de 1 commande / 5 s / table).
    order.update_column(:created_at, 10.seconds.ago)
    round.update_column(:created_at, 10.seconds.ago)

    go = Queue.new
    results = Array.new(2)

    threads = 2.times.map do |index|
      Thread.new do
        ActiveRecord::Base.connection_pool.with_connection do
          go.pop
          results[index] = PlaceOrder.new(
            table: @table,
            order: order,
            items: [ { "menu_item_id" => @eau.id, "qty" => 1 } ],
            idempotency_key: "cle-tour-concurrente"
          ).call
        end
      end
    end

    2.times { go << :go }
    threads.each(&:join)

    assert results.all?(&:success?), results.map(&:error).compact.join(", ")
    assert_equal 1, results.map { |result| result.round.id }.uniq.size
    assert_equal 1, order.order_rounds.where(round_number: 2).count
    assert_equal [ 1, 2 ], order.order_rounds.order(:round_number).pluck(:round_number)
  end

  private

  def wait_until_blocked(backend_pid, timeout: 5)
    deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + timeout
    loop do
      # uncached : sans cela le query cache de Rails sert indéfiniment le premier 0.
      blocked = ActiveRecord::Base.uncached do
        ActiveRecord::Base.connection.select_value(
          ActiveRecord::Base.sanitize_sql_array(
            [ "SELECT count(*) FROM pg_locks WHERE NOT granted AND pid = ?", backend_pid ]
          )
        ).to_i
      end
      return true if blocked.positive?
      return false if Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline

      sleep 0.02
    end
  end
end
