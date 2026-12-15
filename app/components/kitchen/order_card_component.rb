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

    def status_class
      "kitchen-card kitchen-card--#{order.status}"
    end

    def status_pill_class
      "kitchen-status-pill kitchen-status-pill--#{order.status}"
    end

    def order_time
      order.created_at.strftime("%H:%M")
    end

    def elapsed_label
      minutes = ((Time.current - order.created_at) / 60).floor
      return "à l'instant" if minutes < 1
      return "il y a #{minutes} min" if minutes < 60

      hours = minutes / 60
      "il y a #{hours} h"
    end
  end
end
