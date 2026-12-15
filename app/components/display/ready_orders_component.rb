module Display
  # Liste des numéros prêts pour l'écran d'appel — ex-partial display/_ready_orders (COM-68 lot B).
  class ReadyOrdersComponent < ViewComponent::Base
    attr_reader :orders

    def initialize(orders: [])
      @orders = orders
    end
  end
end
