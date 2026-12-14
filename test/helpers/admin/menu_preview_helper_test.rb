require "test_helper"

class Admin::MenuPreviewHelperTest < ActionView::TestCase
  include Admin::MenuPreviewHelper

  setup do
    @restaurant = Restaurant.create!(name: "Test Resto", slug: "test-preview-helper")
  end

  test "avec une table active, le lien « Voir la carte client » pointe vers /r/:slug/t/:token" do
    table = @restaurant.tables.create!(label: "7", active: true)

    fragment = render_fragment(client_menu_preview_link(@restaurant))
    link = fragment.at_css("a")

    assert_equal "Voir la carte client", link.text
    assert_equal "/r/test-preview-helper/t/#{table.token}", link["href"]
    assert_equal "_blank", link["target"]
    assert_not_includes fragment.text, "Créez d'abord une table"
  end

  test "sans table active, affiche le message d'aide et le lien vers /admin/tables" do
    @restaurant.tables.create!(label: "1", active: false)

    fragment = render_fragment(client_menu_preview_link(@restaurant))

    assert_includes fragment.text, "Créez d'abord une table"
    assert_equal "/admin/tables", fragment.at_css("a")["href"]
    assert_nil fragment.at_css("a[href^='/r/']")
  end

  test "sans aucune table, affiche aussi le message d'aide" do
    fragment = render_fragment(client_menu_preview_link(@restaurant))

    assert_includes fragment.text, "Créez d'abord une table"
  end

  private

  def render_fragment(html)
    Nokogiri::HTML::DocumentFragment.parse(html)
  end
end
