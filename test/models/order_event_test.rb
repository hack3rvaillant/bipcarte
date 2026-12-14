require "test_helper"

class OrderEventTest < ActiveSupport::TestCase
  setup do
    @restaurant = Restaurant.create!(name: "Test Resto", slug: "test-events")
    @table = @restaurant.tables.create!(label: "Table 1")
    @order = @restaurant.orders.create!(table: @table)
  end

  test "refuse un statut cible inconnu" do
    event = @order.order_events.new(to_status: "perdue")
    assert_not event.valid?
    assert event.errors[:to_status].any?
  end

  test "horodate automatiquement la création" do
    event = @order.order_events.create!(to_status: "preparing", actor: "staff")
    assert event.created_at.present?
    assert_equal "staff", event.actor
  end

  test "la commande expose ses événements dans l'ordre chronologique" do
    first = @order.order_events.create!(to_status: "preparing")
    second = @order.order_events.create!(to_status: "ready")

    assert_equal [ first, second ], @order.order_events.to_a
  end

  test "transition vers un statut invalide laisse la commande intacte" do
    assert_raises(ActiveRecord::RecordInvalid) do
      @order.transition_to!("perdue", actor: "staff")
    end
    assert_equal "received", @order.reload.status
    assert_empty @order.order_events
  end
end
