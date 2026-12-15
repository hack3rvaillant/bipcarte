# État du tableau de bord /admin : compteurs et aperçu client dérivés d'une
# seule source, pour que bandeaux d'état vide, compteurs et raccourci
# « Voir la carte client » ne divergent jamais (une table inactive n'est ni
# comptée ni ouvrable en aperçu client).
class AdminDashboardSummary
  attr_reader :categories_count, :menu_items_count, :active_tables_count, :preview

  def initialize(restaurant)
    @categories_count = restaurant.categories.count
    @menu_items_count = restaurant.menu_items.count
    @active_tables_count = restaurant.tables.active.count
    @preview = ClientMenuPreview.new(restaurant)
  end

  def menu_empty?
    categories_count.zero?
  end

  def tables_inactive?
    active_tables_count.zero?
  end

  def active_tables_label
    word = active_tables_count > 1 ? "tables actives" : "table active"
    "#{active_tables_count} #{word}"
  end
end
