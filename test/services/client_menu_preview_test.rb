require "test_helper"

class ClientMenuPreviewTest < ActiveSupport::TestCase
  setup do
    @restaurant = Restaurant.create!(name: "Test Resto", slug: "test-preview")
  end

  test "choisit la première table active du restaurant" do
    inactive = @restaurant.tables.create!(label: "1", active: false)
    active = @restaurant.tables.create!(label: "2", active: true)
    @restaurant.tables.create!(label: "3", active: true)

    preview = ClientMenuPreview.new(@restaurant)

    assert preview.available?
    assert_equal active.id, preview.table.id
    assert_equal "/r/test-preview/t/#{active.token}", preview.path
    assert_not_includes preview.path, inactive.token
  end

  test "sans table active, aucun aperçu n'est disponible" do
    @restaurant.tables.create!(label: "1", active: false)

    preview = ClientMenuPreview.new(@restaurant)

    assert_not preview.available?
    assert_nil preview.path
  end

  test "sans aucune table, aucun aperçu n'est disponible" do
    preview = ClientMenuPreview.new(@restaurant)

    assert_not preview.available?
    assert_nil preview.path
  end

  test "ignore les tables d'un autre restaurant" do
    other = Restaurant.create!(name: "Autre", slug: "autre-preview")
    other.tables.create!(label: "1", active: true)

    preview = ClientMenuPreview.new(@restaurant)

    assert_not preview.available?
    assert_nil preview.path
  end
end
