require "test_helper"

class OrderBroadcastJobTest < ActiveJob::TestCase
  include ActionCable::TestHelper

  def with_stub(klass, method_name, implementation)
    original = klass.method(method_name)
    klass.define_singleton_method(method_name) { |*args, **kwargs, &block| implementation.call(*args, **kwargs, &block) }
    yield
  ensure
    klass.define_singleton_method(method_name, original)
  end

  setup do
    @restaurant = restaurants(:bipcarte)
    @table = @restaurant.tables.create!(label: "Table 5", token: "broadcast-token-5")
    @category = @restaurant.categories.create!(name: "Kebabs", position: 0)
    @kebab = @restaurant.menu_items.create!(category: @category, name: "Kebab", price_cents: 850, station: "cuisine")
  end

  def create_order
    order = @restaurant.orders.create!(table: @table)
    round = order.order_rounds.create!
    round.order_items.create!(menu_item: @kebab, name_snapshot: "Kebab", unit_price_cents: 850, qty: 1, station: "cuisine")
    order
  end

  test "la création d'une commande et sa transition enfilent un broadcast" do
    order = nil
    assert_enqueued_jobs 1, only: OrderBroadcastJob do
      order = @restaurant.orders.create!(table: @table)
    end

    clear_enqueued_jobs
    assert_enqueued_jobs 1, only: OrderBroadcastJob do
      order.transition_to!("preparing", actor: "staff")
    end
  end

  test "le job diffuse sur /kitchen, le suivi client et /display" do
    order = create_order
    order.transition_to!("preparing", actor: "staff")

    assert_broadcasts("kitchen_orders_#{@restaurant.id}", 1) do
      assert_broadcasts("order_#{order.id}", 1) do
        assert_broadcasts("display_#{@restaurant.id}", 1) do
          OrderBroadcastJob.perform_now(order.id)
        end
      end
    end

    tracking = capture_broadcasts("order_#{order.id}") { OrderBroadcastJob.perform_now(order.id) }.sole
    assert_includes tracking, "En préparation"
    assert_includes tracking, "order_status_#{order.id}"
    assert_includes tracking, 'data-order-status="preparing"'

    kitchen = capture_broadcasts("kitchen_orders_#{@restaurant.id}") { OrderBroadcastJob.perform_now(order.id) }.sole
    assert_includes kitchen, "kitchen_board"
    assert_includes kitchen, order.ticket_label
  end

  test "quand une commande passe Prête, /display reçoit son numéro" do
    order = create_order
    order.transition_to!("preparing", actor: "staff")
    order.transition_to!("ready", actor: "staff")

    display = capture_broadcasts("display_#{@restaurant.id}") { OrderBroadcastJob.perform_now(order.id) }.sole
    assert_includes display, "display_ready_orders"
    assert_includes display, order.ticket_label
    assert_includes display, "display-ready-number"
  end

  test "quand une commande passe Prête, le suivi reçoit la bannière plein écran" do
    order = create_order
    order.transition_to!("preparing", actor: "staff")

    preparing = capture_broadcasts("order_#{order.id}") { OrderBroadcastJob.perform_now(order.id) }.sole
    assert_not_includes preparing, "data-ready-banner"

    order.transition_to!("ready", actor: "staff")
    ready = capture_broadcasts("order_#{order.id}") { OrderBroadcastJob.perform_now(order.id) }.sole
    assert_includes ready, "order_status_#{order.id}"
    assert_includes ready, "data-ready-banner"
    assert_includes ready, 'role="alert"'
    assert_includes ready, "Commande #{order.ticket_label} prête !"
    assert_includes ready, "à régler au comptoir"
  end

  test "quand une commande passe Servie, /display retire le numéro et le suivi retire la bannière" do
    order = create_order
    order.transition_to!("preparing", actor: "staff")
    order.transition_to!("ready", actor: "staff")
    order.transition_to!("served", actor: "staff")

    display = capture_broadcasts("display_#{@restaurant.id}") { OrderBroadcastJob.perform_now(order.id) }.sole
    assert_not_includes display, order.ticket_label
    assert_includes display, "Aucune commande prête"

    tracking = capture_broadcasts("order_#{order.id}") { OrderBroadcastJob.perform_now(order.id) }.sole
    assert_not_includes tracking, "data-ready-banner"
    assert_includes tracking, "Commande servie"
  end

  test "échec du broadcast : la transition reste commitée, le job ne lève pas et ne boucle pas" do
    order = create_order
    clear_enqueued_jobs
    order.transition_to!("preparing", actor: "staff")

    attempts = 0
    failure = lambda do |*|
      attempts += 1
      raise "ActionCable indisponible"
    end
    log_output = StringIO.new
    original_logger = Rails.logger
    Rails.logger = ActiveSupport::Logger.new(log_output)
    with_stub(Turbo::StreamsChannel, :broadcast_update_to, failure) do
      # 3 tentatives bornées (attente exponentielle) : on avance l'horloge de test.
      3.times { perform_enqueued_jobs only: OrderBroadcastJob, at: 1.hour.from_now }
    end

    assert_equal OrderBroadcastJob::MAX_ATTEMPTS, attempts
    assert_equal "preparing", order.reload.status
    assert_equal 1, order.order_events.count
    assert_no_enqueued_jobs only: OrderBroadcastJob
    assert_includes log_output.string, "order=#{order.id}"
  ensure
    Rails.logger = original_logger
  end

  test "file saturée (impossible d'enfiler) : la transition aboutit quand même" do
    order = create_order

    with_stub(OrderBroadcastJob, :perform_later, ->(*) { raise "file Solid Queue saturée" }) do
      assert_nothing_raised { order.transition_to!("preparing", actor: "staff") }
    end

    assert_equal "preparing", order.reload.status
    assert_equal 1, order.order_events.count
  end

  test "plusieurs commandes en file sont toutes diffusées sans perte" do
    orders = 3.times.map { create_order }

    perform_enqueued_jobs only: OrderBroadcastJob

    assert_broadcasts("kitchen_orders_#{@restaurant.id}", orders.size)
    assert_broadcasts("display_#{@restaurant.id}", orders.size)
    orders.each do |order|
      assert_broadcasts("order_#{order.id}", 1)
    end
  end

  test "une commande supprimée entre-temps est ignorée proprement" do
    assert_nothing_raised { OrderBroadcastJob.perform_now(-1) }
  end
end
