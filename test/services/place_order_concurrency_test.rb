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
      ActiveRecord::Base.connection_pool.with_connection do
        PlaceOrder.new(
          table: @table,
          items: [ { "menu_item_id" => @eau.id, "qty" => 1 } ],
          idempotency_key: "cle-concurrente"
        ).call
      end
    end

    # Laisse au concurrent le temps d'atteindre le verrou de table avant le commit.
    sleep 0.2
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
end
