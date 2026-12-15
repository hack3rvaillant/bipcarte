module Kitchen
  # Board KDS trois colonnes (Nouvelles / En préparation / Prêtes) —
  # ex-partial kitchen/orders/_board (COM-68 lot B).
  class BoardComponent < ViewComponent::Base
    STATUSES = %w[received preparing ready].freeze

    EMPTY_MESSAGE_KEYS = {
      "received" => "bipcarte.kitchen.board.empty.received",
      "preparing" => "bipcarte.kitchen.board.empty.preparing",
      "ready" => "bipcarte.kitchen.board.empty.ready"
    }.freeze

    attr_reader :orders, :read_only

    def initialize(orders:, read_only: false)
      @orders = orders
      @read_only = read_only
    end

    def read_only?
      read_only
    end

    def column_orders(status)
      grouped.fetch(status, [])
    end

    def section_title(status)
      helpers.kitchen_section_title(status)
    end

    def empty_message(status)
      key = EMPTY_MESSAGE_KEYS.fetch(status.to_s, "bipcarte.kitchen.board.empty.default")
      I18n.t(key)
    end

    private

      def grouped
        @grouped ||= orders.group_by(&:status)
      end
  end
end
