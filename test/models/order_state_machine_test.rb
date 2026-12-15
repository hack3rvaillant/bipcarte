require "test_helper"

# COM-85 — state machine AASM des statuts de commande (F27).
# La machine est persistée sur la colonne string `status`, sans migration :
# received -> preparing -> ready -> served, un événement AASM par étape.
class OrderStateMachineTest < ActiveSupport::TestCase
  setup do
    @restaurant = Restaurant.create!(name: "Test AASM", slug: "test-aasm")
    @table = @restaurant.tables.create!(label: "Table 1")
    @order = @restaurant.orders.create!(table: @table)
  end

  test "la state machine AASM persiste sur la colonne status avec les 4 états" do
    assert_equal :status, Order.aasm.attribute_name
    assert_equal %i[received preparing ready served], Order.aasm.states.map(&:name)
    assert_equal :received, Order.new.aasm.current_state
    assert_equal :received, @order.aasm.current_state
  end

  test "seule l'étape suivante est autorisée à chaque état (transitions strictes AASM)" do
    assert_equal [ :start_preparing ], permitted_events
    assert_equal "preparing", transition!("preparing")
    assert_equal [ :mark_ready ], permitted_events
    assert_equal "ready", transition!("ready")
    assert_equal [ :serve ], permitted_events
    assert_equal "served", transition!("served")
    assert_empty permitted_events
    assert_equal :served, @order.aasm.current_state
  end

  test "refuse une transition interdite avec Order::InvalidTransition et le message français" do
    error = assert_raises(Order::InvalidTransition) do
      @order.transition_to!("ready", actor: "staff")
    end

    assert_not_kind_of AASM::InvalidTransition, error
    assert_equal "Transition invalide : received → ready.", error.message
    assert_equal "received", @order.reload.status
    assert_empty @order.order_events
  end

  test "refuse un statut inconnu sans passer par AASM" do
    error = assert_raises(Order::InvalidTransition) do
      @order.transition_to!("perdue", actor: "staff")
    end

    assert_equal "Transition invalide : received → perdue.", error.message
    assert_equal "received", @order.reload.status
  end

  test "les événements AASM ne sont pas une porte d'entrée publique" do
    assert_raises(NoMethodError) { @order.start_preparing!(actor: "staff") }

    assert_equal "received", @order.reload.status
    assert_empty @order.order_events
  end

  test "OrderEvent est journalisé dans la même transaction que le statut" do
    failing_events = Object.new
    def failing_events.create!(**)
      raise ActiveRecord::RecordInvalid.new(OrderEvent.new)
    end
    @order.define_singleton_method(:order_events) { failing_events }

    assert_raises(ActiveRecord::RecordInvalid) do
      @order.transition_to!("preparing", actor: "staff")
    end

    assert_equal "received", @order.reload.status
    assert_empty OrderEvent.where(order_id: @order.id)
  end

  private
    def transition!(status)
      @order.transition_to!(status, actor: "staff")
      @order.reload.status
    end

    def permitted_events
      @order.aasm.events(permitted: true).map(&:name)
    end
end
