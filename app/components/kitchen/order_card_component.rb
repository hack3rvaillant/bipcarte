module Kitchen
  # Carte de commande du KDS — ex-partial kitchen/orders/_card (COM-68 lot B).
  # Les tours sont exposés en slot de collection (`renders_many :rounds`) :
  # le composant les alimente depuis la commande, le markup reste dans les templates.
  # read_only: true (COM-108) masque les boutons de transition (vue démo publique).
  class OrderCardComponent < ViewComponent::Base
    renders_many :rounds, Kitchen::OrderRoundComponent

    attr_reader :order, :read_only

    def initialize(order:, read_only: false)
      @order = order
      @read_only = read_only
      order.order_rounds.sort_by(&:round_number).each do |round|
        with_round(round: round, read_only: read_only)
      end
    end

    def read_only?
      read_only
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
      return I18n.t("bipcarte.kitchen.order_card.elapsed.just_now") if minutes < 1
      return I18n.t("bipcarte.kitchen.order_card.elapsed.minutes", minutes: minutes) if minutes < 60

      hours = minutes / 60
      I18n.t("bipcarte.kitchen.order_card.elapsed.hours", hours: hours)
    end
  end
end
