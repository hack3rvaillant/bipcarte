module Customer
  # Statut de commande du suivi client — ex-partial customer/orders/_status (COM-68 lot B).
  class OrderStatusComponent < ViewComponent::Base
    attr_reader :order

    def initialize(order:)
      @order = order
    end
  end
end
