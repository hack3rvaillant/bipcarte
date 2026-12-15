module Kitchen
  # Board KDS trois colonnes (Nouvelles / En préparation / Prêtes) —
  # ex-partial kitchen/orders/_board (COM-68 lot B).
  class BoardComponent < ViewComponent::Base
    STATUSES = %w[received preparing ready].freeze

    EMPTY_MESSAGES = {
      "received" => "Aucune nouvelle commande — la prochaine apparaîtra ici.",
      "preparing" => "Rien en préparation pour l'instant.",
      "ready" => "Aucune commande prête à appeler."
    }.freeze

    attr_reader :orders

    def initialize(orders:)
      @orders = orders
    end

    def column_orders(status)
      grouped.fetch(status, [])
    end

    def section_title(status)
      helpers.kitchen_section_title(status)
    end

    def empty_message(status)
      EMPTY_MESSAGES.fetch(status.to_s, "Aucune commande.")
    end

    private

      def grouped
        @grouped ||= orders.group_by(&:status)
      end
  end
end
