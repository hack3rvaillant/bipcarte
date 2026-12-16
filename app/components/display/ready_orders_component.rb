module Display
  # Liste des numéros prêts pour l'écran d'appel — ex-partial display/_ready_orders (COM-68 lot B).
  # Mode `service_table` (COM-152) : aucun numéro n'est appelé, écran neutre indiquant que
  # les commandes sont apportées en salle.
  class ReadyOrdersComponent < ViewComponent::Base
    SERVICE_MODES = %w[comptoir service_table].freeze

    attr_reader :orders, :service_mode

    def initialize(orders: [], service_mode: "comptoir")
      @orders = orders
      @service_mode = SERVICE_MODES.include?(service_mode.to_s) ? service_mode.to_s : "comptoir"
    end

    def call_numbers?
      service_mode == "comptoir"
    end
  end
end
