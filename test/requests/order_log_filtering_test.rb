require "test_helper"
require "stringio"

# Non-régression RGPD (COM-41) : la note libre client (`items[].note`, F05) ne doit
# jamais apparaître en clair dans les logs. Action Controller journalise les
# paramètres filtrés au niveau `info` ; `:note` est donc dans filter_parameters.
class OrderLogFilteringTest < ActionDispatch::IntegrationTest
  SENTINEL_NOTE = "Allergie arachide masquee — donnée de santé sentinelle"

  setup do
    @restaurant = Restaurant.create!(name: "Kebab du Coin", slug: "bipcarte")
    @table = @restaurant.tables.create!(label: "Table 7", token: "token-table-log", active: true)
    @category = @restaurant.categories.create!(name: "Kebabs", position: 0)
    @kebab = @restaurant.menu_items.create!(category: @category, name: "Kebab classique",
      price_cents: 850, station: "cuisine", position: 0, available: true)
  end

  test "la note client n'apparaît pas en clair dans la ligne Parameters des logs (niveau info)" do
    output = StringIO.new
    captured_logger = Logger.new(output)
    captured_logger.level = Logger::INFO
    original_rails_logger = Rails.logger
    original_controller_logger = ActionController::Base.logger
    Rails.logger = captured_logger
    ActionController::Base.logger = captured_logger

    post "/r/bipcarte/t/#{@table.token}/orders",
      params: { items: [ { menu_item_id: @kebab.id, qty: 1, option_ids: [], note: SENTINEL_NOTE } ] },
      as: :json

    assert_response :created
    assert_equal SENTINEL_NOTE, Order.last.order_rounds.first.order_items.first.note,
      "la note est bien enregistrée côté commande"

    logs = output.string
    assert_includes logs, "Parameters:", "Action Controller journalise bien les paramètres au niveau info"
    refute_includes logs, SENTINEL_NOTE, "la note libre client ne doit pas fuiter dans les logs"
    assert_includes logs, "\"token\" => \"[FILTERED]\"", "le token de table reste filtré"
  ensure
    Rails.logger = original_rails_logger
    ActionController::Base.logger = original_controller_logger
  end

  test "filter_parameters filtre note dans une structure JSON imbriquée items[]" do
    filtered = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)
      .filter({ "items" => [ { "menu_item_id" => 1, "qty" => 1, "note" => SENTINEL_NOTE } ] })

    assert_equal "[FILTERED]", filtered["items"].first["note"]
  end
end
