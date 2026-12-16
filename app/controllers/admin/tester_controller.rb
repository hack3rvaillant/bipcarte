module Admin
  # Page « Tester » du tunnel démo (T3 / COM-131) : le gérant teste seul le
  # parcours réel avec son restaurant (`Current.restaurant` uniquement) — QR
  # scannable de chaque table active, liens vers la carte client, accès cuisine
  # 2e écran et mode d'emploi. Aucune donnée d'un autre restaurant n'est lue.
  class TesterController < BaseController
    def index
      @restaurant = current_restaurant
      @tables = @restaurant.tables.active.includes(:restaurant).order(:label)
      @qr_codes = @tables.to_h { |table| [ table.id, TableQrCode.new(qr_url_for(table)).svg ] }
      @menu_empty = @restaurant.menu_items.none?
    end
  end
end
