module Kitchen
  # Carte de commande du KDS — ex-partial kitchen/orders/_card (COM-68 lot B).
  # Les tours sont exposés en slot de collection (`renders_many :rounds`) :
  # le composant les alimente depuis la commande, le markup reste dans les templates.
  class OrderCardComponent < ViewComponent::Base
    renders_many :rounds, Kitchen::OrderRoundComponent

    attr_reader :order

    def initialize(order:)
      @order = order
      order.order_rounds.sort_by(&:round_number).each do |round|
        with_round(round: round)
      end
    end
  end
end
