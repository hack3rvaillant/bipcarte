module Customer
  # Récapitulatif compact des plats commandés sur le suivi client (COM-53) :
  # une ligne par plat (quantité, nom, options, note, prix TTC), un badge
  # « Tour N » dès qu'un tour supplémentaire a été ajouté, et le total TTC.
  # Le regroupement par tour conserve les classes .order-round / .order-round-title
  # / .order-line-name attendues par les tests du suivi (COM-24).
  class OrderRecapComponent < ViewComponent::Base
    attr_reader :order

    def initialize(order:)
      @order = order
    end

    def lines
      @lines ||= rounds.flat_map { |round| lines_for(round) }
    end

    def lines_for(round)
      round.order_items.sort_by(&:id).map { |item| RecapLine.new(round_number: round.round_number, item: item) }
    end

    def rounds
      @rounds ||= order.order_rounds.includes(:order_items).sort_by(&:round_number)
    end

    def multiple_rounds?
      rounds.size > 1
    end

    def total_cents
      lines.sum { |line| line.item.total_cents }
    end

    def total_price
      MoneyFormatting.cents_to_euros(total_cents)
    end

    def item_price(item)
      MoneyFormatting.cents_to_euros(item.total_cents)
    end

    def options_label(item)
      item.options_snapshot_list.map { |option| option["name"] }.join(" · ")
    end

    private

      # Ligne de récapitulatif : associe le plat à son tour de commande.
      RecapLine = Struct.new(:round_number, :item, keyword_init: true)
  end
end
