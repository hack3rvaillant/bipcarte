require "test_helper"

# F27 — cycle de statuts côté resto : received -> preparing -> ready -> served.
# Chaque transition est horodatée (order_events), porte l'acteur staff, refuse
# les sauts d'étape et les retours arrière. Le verrou de ligne protège des
# doubles clics concurrents (pas de double événement incohérent).
class OrderTransitionTest < ActiveSupport::TestCase
  setup do
    @restaurant = Restaurant.create!(name: "Test Transition", slug: "test-transition")
    @table = @restaurant.tables.create!(label: "Table 1")
    @order = @restaurant.orders.create!(table: @table)
  end

  test "cycle complet received -> preparing -> ready -> served, chaque transition horodatée avec acteur" do
    freeze_time do
      @order.transition_to!("preparing", actor: "staff")
      @order.transition_to!("ready", actor: "staff")
      @order.transition_to!("served", actor: "staff")
    end

    assert_equal "served", @order.reload.status
    events = @order.order_events.reload
    assert_equal [ [ "received", "preparing" ], [ "preparing", "ready" ], [ "ready", "served" ] ],
                 events.map { |event| [ event.from_status, event.to_status ] }
    assert events.all? { |event| event.actor == "staff" }, "chaque événement porte l'acteur staff"
    assert events.all? { |event| event.created_at.present? }, "chaque événement est horodaté"
    assert_equal events.map(&:created_at).sort, events.map(&:created_at), "événements dans l'ordre chronologique"
  end

  test "received -> preparing accepté avec l'acteur demandé" do
    @order.transition_to!("preparing", actor: "staff")

    assert_equal "preparing", @order.reload.status
    event = @order.order_events.sole
    assert_equal "received", event.from_status
    assert_equal "preparing", event.to_status
    assert_equal "staff", event.actor
    assert event.created_at.present?
  end

  test "reopen_for_new_round! refuse une commande servie" do
    @order.transition_to!("preparing", actor: "staff")
    @order.transition_to!("ready", actor: "staff")
    @order.transition_to!("served", actor: "staff")

    assert_raises(Order::InvalidTransition) { @order.reopen_for_new_round! }
    assert_equal "served", @order.reload.status
  end

  test "reopen_for_new_round! laisse une commande Reçue inchangée sans nouvel événement" do
    assert_equal @order, @order.reopen_for_new_round!
    assert_equal "received", @order.reload.status
    assert_empty @order.order_events
  end

  test "refuse le saut d'étape received -> ready" do
    assert_raises(Order::InvalidTransition) { @order.transition_to!("ready", actor: "staff") }

    assert_equal "received", @order.reload.status
    assert_empty @order.order_events
  end

  test "refuse received -> served" do
    assert_raises(Order::InvalidTransition) { @order.transition_to!("served", actor: "staff") }

    assert_equal "received", @order.reload.status
    assert_empty @order.order_events
  end

  test "refuse le retour arrière preparing -> received" do
    @order.transition_to!("preparing", actor: "staff")

    assert_raises(Order::InvalidTransition) { @order.transition_to!("received", actor: "staff") }

    assert_equal "preparing", @order.reload.status
    assert_equal 1, @order.order_events.count
  end

  test "refuse un second passage vers le même statut" do
    @order.transition_to!("preparing", actor: "staff")

    assert_raises(Order::InvalidTransition) { @order.transition_to!("preparing", actor: "staff") }

    assert_equal 1, @order.order_events.count
  end

  test "une commande servie n'accepte plus aucune transition" do
    @order.transition_to!("preparing", actor: "staff")
    @order.transition_to!("ready", actor: "staff")
    @order.transition_to!("served", actor: "staff")

    %w[received preparing ready served].each do |status|
      assert_raises(Order::InvalidTransition) { @order.transition_to!(status, actor: "staff") }
    end
    assert_equal 3, @order.order_events.count
  end

  test "refuse un statut inconnu" do
    assert_raises(Order::InvalidTransition) { @order.transition_to!("perdue", actor: "staff") }

    assert_equal "received", @order.reload.status
    assert_empty @order.order_events
  end
end

# Backpressure : deux clics staff concurrents (deux connexions) sur la même
# transition ne doivent produire qu'un seul événement. Le verrou de ligne
# (SELECT ... FOR UPDATE) sérialise la lecture du statut courant et l'écriture.
class OrderTransitionConcurrencyTest < ActiveSupport::TestCase
  # Les threads ont besoin de transactions indépendantes et commitées.
  self.use_transactional_tests = false

  # Pas de fixtures : elles seraient rechargées/supprimées pendant que les threads travaillent.
  def setup_fixtures; end
  def teardown_fixtures; end

  setup do
    @slug = "transition-concurrency-#{SecureRandom.hex(4)}"
    @restaurant = Restaurant.create!(name: "Concurrence statuts", slug: @slug)
    @table = @restaurant.tables.create!(label: "Table 1")
    @order = @restaurant.orders.create!(table: @table)
  end

  teardown do
    Restaurant.find_by(slug: @slug)&.destroy!
  end

  test "double clic concurrent En préparation : un seul événement, pas de double transition" do
    holder_locked = Queue.new
    release = Queue.new
    contender_pid = Queue.new

    holder = Thread.new do
      ActiveRecord::Base.connection_pool.with_connection do
        Order.transaction do
          locked_order = Order.lock.find(@order.id)
          holder_locked << :locked
          release.pop
          locked_order.transition_to!("preparing", actor: "staff")
        end
      end
    end

    holder_locked.pop

    contender = Thread.new do
      ActiveRecord::Base.connection_pool.with_connection do |connection|
        contender_pid << connection.select_value("SELECT pg_backend_pid()")
        begin
          Order.find(@order.id).transition_to!("preparing", actor: "staff")
          :accepted
        rescue Order::InvalidTransition
          :rejected
        end
      end
    end

    assert wait_until_blocked(contender_pid.pop), "le concurrent doit être bloqué sur le verrou de la commande"
    release << :go
    holder.join
    result = contender.value

    assert_equal :rejected, result, "le second clic doit être refusé (statut déjà passé)"
    @order.reload
    assert_equal "preparing", @order.status
    assert_equal 1, @order.order_events.count
    assert_equal "preparing", @order.order_events.first.to_status
  end

  private
    def wait_until_blocked(backend_pid, timeout: 5)
      deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + timeout
      loop do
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
