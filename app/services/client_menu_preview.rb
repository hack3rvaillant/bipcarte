# Aperçu client (F30) depuis /admin/menu : carte de la première table active
# du restaurant. Aucune table active ⇒ pas d'aperçu possible, le gérant est
# invité à en créer une (écran /admin/tables, livré par COM-12).
class ClientMenuPreview
  TABLES_PATH = "/admin/tables"

  attr_reader :table

  def initialize(restaurant)
    @restaurant = restaurant
    @table = restaurant.tables.active.order(:id).first
  end

  def available?
    table.present?
  end

  def path
    return nil unless available?

    Rails.application.routes.url_helpers.customer_menu_path(slug: @restaurant.slug, token: table.token)
  end
end
