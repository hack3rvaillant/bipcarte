require "test_helper"
require "fugit"

class PurgeExpiredOrdersJobTest < ActiveJob::TestCase
  # Notificateur factice injecté par sous-classe (le vrai AlertNotifier est livré par COM-38).
  class RecordingNotifier
    attr_reader :calls

    def initialize(raise_error: nil)
      @calls = []
      @raise_error = raise_error
    end

    def notify(**kwargs)
      @calls << kwargs
      raise @raise_error if @raise_error
    end
  end

  setup do
    @restaurant = Restaurant.create!(name: "Test Resto", slug: "test-resto-purge")
    @table = @restaurant.tables.create!(label: "Table 1")
    @category = @restaurant.categories.create!(name: "Kebabs", position: 0)
    @item = @restaurant.menu_items.create!(category: @category, name: "Kebab", price_cents: 850, station: "cuisine")
  end

  def create_order(date:, status: "received", rounds: 1, items_per_round: 1, restaurant: @restaurant, table: @table)
    order = restaurant.orders.create!(table: table, ticket_date: date, status: status)
    order.order_events.create!(to_status: status)
    rounds.times do
      round = order.order_rounds.create!
      items_per_round.times do
        round.order_items.create!(menu_item: @item, name_snapshot: "Kebab", unit_price_cents: 850, qty: 1, station: "cuisine")
      end
    end
    order
  end

  # Sous-classe nommée du job : injecte le notificateur factice (sans dépendre
  # d'AlertNotifier, livré par COM-38) et permet de forcer un échec de suppression.
  class AlertingPurgeJob < PurgeExpiredOrdersJob
    class << self
      attr_accessor :notifier, :deletion_error
    end

    private

      def alert_notifier
        self.class.notifier
      end

      def delete_batch(_order_ids)
        raise self.class.deletion_error if self.class.deletion_error
        super
      end
  end

  class FailingPurgeJob < PurgeExpiredOrdersJob
    class << self
      attr_accessor :deletion_error
    end

    private

      def delete_batch(_order_ids)
        raise self.class.deletion_error if self.class.deletion_error
        super
      end
  end

  # Échoue APRÈS avoir supprimé les enfants (events, items, rounds), juste avant le
  # DELETE parent : vérifie que la transaction du lot restaure les enfants.
  class FailingParentDeleteJob < PurgeExpiredOrdersJob
    private

      def delete_batch(order_ids)
        round_ids = OrderRound.where(order_id: order_ids).pluck(:id)
        OrderEvent.where(order_id: order_ids).delete_all
        OrderItem.where(round_id: round_ids).delete_all
        OrderRound.where(order_id: order_ids).delete_all
        raise RuntimeError, "échec du DELETE parent"
      end
  end

  setup do
    AlertingPurgeJob.notifier = nil
    AlertingPurgeJob.deletion_error = nil
    FailingPurgeJob.deletion_error = nil
  end

  teardown do
    AlertingPurgeJob.notifier = nil
    AlertingPurgeJob.deletion_error = nil
    FailingPurgeJob.deletion_error = nil
  end

  test "supprime une commande de 31 jours et toutes ses dépendances, sans ligne orpheline" do
    old_order = create_order(date: 31.days.ago.to_date, rounds: 2, items_per_round: 2)
    old_round_ids = old_order.order_rounds.pluck(:id)

    counts = PurgeExpiredOrdersJob.perform_now

    assert_not Order.exists?(old_order.id)
    assert_equal 0, OrderEvent.where(order_id: old_order.id).count
    assert_equal 0, OrderRound.where(order_id: old_order.id).count
    assert_equal 0, OrderItem.where(round_id: old_round_ids).count
    assert_equal 1, counts[:orders]
    assert_equal 1, counts[:order_events]
    assert_equal 2, counts[:order_rounds]
    assert_equal 4, counts[:order_items]
  end

  test "conserve intacte une commande de 29 jours et ses dépendances" do
    recent = create_order(date: 29.days.ago.to_date, rounds: 2, items_per_round: 2)

    PurgeExpiredOrdersJob.perform_now

    assert Order.exists?(recent.id)
    assert_equal 1, recent.order_events.count
    assert_equal 2, recent.order_rounds.count
    assert_equal 4, OrderItem.where(round_id: recent.order_rounds.pluck(:id)).count
  end

  test "la frontière de 30 jours est exclusive : conserve le jour pile à 30 jours, purge au-delà" do
    boundary = create_order(date: 30.days.ago.to_date)
    expired = create_order(date: 31.days.ago.to_date)

    PurgeExpiredOrdersJob.perform_now

    assert Order.exists?(boundary.id)
    assert_not Order.exists?(expired.id)
  end

  test "conserve les commandes du jour, actives ou non" do
    received = create_order(date: Date.current, status: "received")
    preparing = create_order(date: Date.current, status: "preparing")
    served = create_order(date: Date.current, status: "served")

    assert_no_difference -> { Order.count } do
      PurgeExpiredOrdersJob.perform_now
    end

    assert Order.exists?(received.id)
    assert Order.exists?(preparing.id)
    assert Order.exists?(served.id)
  end

  test "une commande ancienne encore active est purgée (règle d'ancienneté seule, pas de PII)" do
    stale_active = create_order(date: 45.days.ago.to_date, status: "preparing")

    PurgeExpiredOrdersJob.perform_now

    assert_not Order.exists?(stale_active.id)
  end

  test "ne touche à aucun autre modèle ni aux commandes récentes d'un autre restaurant" do
    old_order = create_order(date: 31.days.ago.to_date)
    other_resto = Restaurant.create!(name: "Autre Resto", slug: "autre-resto-purge")
    other_table = other_resto.tables.create!(label: "Table 1")
    other_recent = create_order(date: 2.days.ago.to_date, restaurant: other_resto, table: other_table)

    counts_before = [ Restaurant.count, Table.count, Category.count, MenuItem.count ]

    PurgeExpiredOrdersJob.perform_now

    assert_equal counts_before, [ Restaurant.count, Table.count, Category.count, MenuItem.count ]
    assert_not Order.exists?(old_order.id)
    assert Order.exists?(other_recent.id)
    assert OrderItem.exists?(round_id: other_recent.order_rounds.first.id)
  end

  test "préserve la numérotation journalière du jour courant après purge" do
    create_order(date: 31.days.ago.to_date)
    first_today = create_order(date: Date.current)
    assert_equal 1, first_today.ticket_number

    PurgeExpiredOrdersJob.perform_now

    second_today = @restaurant.orders.create!(table: @table, ticket_date: Date.current)
    assert_equal 2, second_today.ticket_number
  end

  test "idempotent : une seconde exécution immédiate ne supprime rien et ne lève pas" do
    create_order(date: 31.days.ago.to_date)

    first = PurgeExpiredOrdersJob.perform_now
    assert_equal 1, first[:orders]

    second = nil
    assert_nothing_raised { second = PurgeExpiredOrdersJob.perform_now }
    assert_equal({ orders: 0, order_events: 0, order_items: 0, order_rounds: 0 }, second)
  end

  test "verrou anti-double-exécution : une purge concurrente est ignorée tant que le verrou est détenu" do
    old_order = create_order(date: 31.days.ago.to_date)
    # Une autre session Postgres (connexion PG brute, hors pool Active Record) détient
    # le verrou, comme une seconde exécution concurrente du job.
    conninfo = ActiveRecord::Base.connection.raw_connection.conninfo_hash
    params = {
      host: conninfo[:hostaddr]&.split(",")&.first || conninfo[:host]&.split(",")&.first,
      port: conninfo[:port]&.split(",")&.first,
      user: conninfo[:user],
      password: conninfo[:password],
      dbname: conninfo[:dbname]
    }.compact
    holder = PG.connect(params)
    key = PurgeExpiredOrdersJob::ADVISORY_LOCK_KEY
    begin
      assert_equal "t", holder.exec_params("SELECT pg_try_advisory_lock($1)", [ key ]).getvalue(0, 0)

      counts = PurgeExpiredOrdersJob.perform_now

      assert Order.exists?(old_order.id), "la purge concurrente ne doit rien supprimer"
      assert_equal({ orders: 0, order_events: 0, order_items: 0, order_rounds: 0 }, counts)
    ensure
      holder.exec_params("SELECT pg_advisory_unlock($1)", [ key ])
      holder.close
    end

    # Verrou libéré : l'exécution suivante purge normalement (le verrou n'a pas fui).
    assert_equal 1, PurgeExpiredOrdersJob.perform_now[:orders]
    assert_not Order.exists?(old_order.id)
  end

  test "un échec de la purge alerte via AlertNotifier puis re-lève l'erreur d'origine" do
    old_order = create_order(date: 31.days.ago.to_date)
    notifier = RecordingNotifier.new
    AlertingPurgeJob.notifier = notifier
    AlertingPurgeJob.deletion_error = RuntimeError.new("base indisponible")

    error = assert_raises(RuntimeError) { AlertingPurgeJob.new.perform }

    assert_equal "base indisponible", error.message
    assert_equal 1, notifier.calls.size
    call = notifier.calls.first
    assert_includes call[:title], "purge RGPD"
    assert_includes call[:body], "RuntimeError: base indisponible"
    assert_includes call[:body], "job=#{AlertingPurgeJob.name}"
    assert_includes call[:body], "env=#{Rails.env}"
    assert_equal :critical, call[:severity]
    assert_equal PurgeExpiredOrdersJob::SOURCE_NAME, call[:source]
    assert Order.exists?(old_order.id), "la transaction en échec ne supprime rien"
  end

  test "un échec d'AlertNotifier ne masque pas l'erreur d'origine" do
    create_order(date: 31.days.ago.to_date)
    notifier = RecordingNotifier.new(raise_error: RuntimeError.new("webhook injoignable"))
    AlertingPurgeJob.notifier = notifier
    AlertingPurgeJob.deletion_error = RuntimeError.new("base indisponible")

    error = assert_raises(RuntimeError) { AlertingPurgeJob.new.perform }

    assert_equal "base indisponible", error.message
    assert_equal 1, notifier.calls.size
  end

  test "le seam d'alerte par défaut pointe sur AlertNotifier (COM-38)" do
    assert_equal AlertNotifier, PurgeExpiredOrdersJob.new.send(:alert_notifier)
  end

  test "un échec réel de la purge appelle AlertNotifier avec son contrat (aucun ArgumentError)" do
    create_order(date: 31.days.ago.to_date)
    calls = []
    original_notify = AlertNotifier.method(:notify)
    FailingPurgeJob.deletion_error = RuntimeError.new("base indisponible")
    AlertNotifier.define_singleton_method(:notify) { |**kwargs| calls << kwargs }

    begin
      error = assert_raises(RuntimeError) { FailingPurgeJob.new.perform }

      assert_equal "base indisponible", error.message
    ensure
      AlertNotifier.define_singleton_method(:notify, original_notify)
    end

    assert_equal 1, calls.size
    assert_equal :critical, calls.first[:severity]
    assert_equal PurgeExpiredOrdersJob::SOURCE_NAME, calls.first[:source]
    assert_includes calls.first[:title], "purge RGPD"
    assert_includes calls.first[:body], "RuntimeError: base indisponible"
  end

  test "la purge est planifiée chaque nuit à 03:30 en production (config/recurring.yml)" do
    config = YAML.load_file(Rails.root.join("config/recurring.yml"))
    entry = config.dig("production", "purge_expired_orders")

    assert_equal "PurgeExpiredOrdersJob", entry["class"]
    assert_equal "default", entry["queue"]
    cron = Fugit.parse(entry["schedule"])
    assert_instance_of Fugit::Cron, cron
    assert_equal Time.utc(2026, 12, 15, 3, 30, 0), cron.next_time(Time.utc(2026, 12, 15)).to_t
  end

  test "un échec transitoire est retenté par ActiveJob un nombre borné de fois, puis re-lève et n'alerte qu'une fois" do
    create_order(date: 31.days.ago.to_date)
    notifier = RecordingNotifier.new
    AlertingPurgeJob.notifier = notifier
    AlertingPurgeJob.deletion_error = RuntimeError.new("deadlock")
    job = AlertingPurgeJob.new

    (PurgeExpiredOrdersJob::MAX_ATTEMPTS - 1).times do
      assert_enqueued_jobs 1, only: AlertingPurgeJob do
        job.perform_now
      end
      assert_empty notifier.calls, "pas d'alerte sur une tentative qui sera retentée"
    end

    # Dernière tentative : plus de retry (aucun job enfilé), l'erreur remonte pour
    # que Solid Queue marque l'exécution en échec, et une seule alerte critique part.
    assert_no_enqueued_jobs only: AlertingPurgeJob do
      assert_raises(RuntimeError) { job.perform_now }
    end
    assert_equal 1, notifier.calls.size
  end

  test "purge 501 commandes expirées en plusieurs lots et additionne les compteurs" do
    cutoff = 31.days.ago.to_date
    now = Time.current
    rows = (1..PurgeExpiredOrdersJob::BATCH_SIZE + 1).map do |index|
      { restaurant_id: @restaurant.id, table_id: @table.id, ticket_date: cutoff,
        ticket_number: index, status: "served", created_at: now, updated_at: now }
    end
    Order.insert_all!(rows)
    order_ids = Order.where(ticket_date: cutoff).pluck(:id)

    OrderEvent.insert_all!(order_ids.map do |order_id|
      { order_id: order_id, to_status: "received", created_at: now }
    end)
    OrderRound.insert_all!(order_ids.map do |order_id|
      { order_id: order_id, round_number: 1, created_at: now }
    end)
    round_ids = OrderRound.where(order_id: order_ids).pluck(:id)
    OrderItem.insert_all!(round_ids.map do |round_id|
      { round_id: round_id, menu_item_id: @item.id, name_snapshot: "Kebab",
        unit_price_cents: 850, qty: 1, station: "cuisine", created_at: now, updated_at: now }
    end)

    counts = PurgeExpiredOrdersJob.perform_now

    assert_equal PurgeExpiredOrdersJob::BATCH_SIZE + 1, counts[:orders]
    assert_equal PurgeExpiredOrdersJob::BATCH_SIZE + 1, counts[:order_events]
    assert_equal PurgeExpiredOrdersJob::BATCH_SIZE + 1, counts[:order_rounds]
    assert_equal PurgeExpiredOrdersJob::BATCH_SIZE + 1, counts[:order_items]
    assert_equal 0, Order.where(ticket_date: cutoff).count
    assert_equal 0, OrderEvent.where(order_id: order_ids).count
    assert_equal 0, OrderRound.where(order_id: order_ids).count
    assert_equal 0, OrderItem.where(round_id: round_ids).count
  end

  test "un échec après suppression des enfants annule toute la transaction du lot (aucun orphelin)" do
    old_order = create_order(date: 31.days.ago.to_date, rounds: 2, items_per_round: 2)
    round_ids = old_order.order_rounds.pluck(:id)

    assert_raises(RuntimeError) { FailingParentDeleteJob.new.perform }

    assert Order.exists?(old_order.id), "la commande parente est restaurée"
    assert_equal 1, OrderEvent.where(order_id: old_order.id).count
    assert_equal 2, OrderRound.where(order_id: old_order.id).count
    assert_equal 4, OrderItem.where(round_id: round_ids).count
    assert_equal 0, OrderItem.where.not(round_id: OrderRound.select(:id)).count, "aucun item orphelin"
  end

  test "frontière d'ancienneté alignée sur Date.current : 23:59 conserve J-30, 00:01 purge J-30" do
    boundary_id = nil

    travel_to Time.zone.local(2026, 12, 15, 23, 59, 0) do
      boundary = create_order(date: Date.current - 30) # 2026-11-15
      boundary_id = boundary.id
      expired = create_order(date: Date.current - 31)  # 2026-11-14

      counts = PurgeExpiredOrdersJob.perform_now

      assert Order.exists?(boundary_id), "le jour pile à 30 jours est conservé"
      assert_not Order.exists?(expired.id)
      assert_equal 1, counts[:orders]
    end

    travel_to Time.zone.local(2026, 12, 16, 0, 1, 0) do
      counts = PurgeExpiredOrdersJob.perform_now

      assert_not Order.exists?(boundary_id), "au lendemain 00:01, la même date J-30 devient expirée"
      assert_equal 1, counts[:orders]
    end
  end
end
