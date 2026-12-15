module Customer
  # Statut de commande du suivi client — ex-partial customer/orders/_status (COM-68
  # lot B), enrichi par COM-53 : pastille de statut + frise des 3 étapes
  # Reçue → En préparation → Prête (les libellés portent l'information, jamais la
  # couleur seule ; l'étape courante est marquée `aria-current="step"`).
  #
  # C'est aussi la cible des mises à jour Turbo Stream `order_status_<id>`
  # diffusées par OrderBroadcast : le composant reste donc autonome (pastille
  # incluse) pour qu'un remplacement de fragment suffise.
  class OrderStatusComponent < ViewComponent::Base
    STEPS = [
      { status: "received", label: "Reçue" },
      { status: "preparing", label: "En préparation" },
      { status: "ready", label: "Prête" }
    ].freeze

    attr_reader :order, :status

    def initialize(order:)
      @order = order
      @status = order.status.to_s
    end

    def step_state(step_status)
      return "done" if status == "served"
      return "current" if step_status == status

      step_index(step_status) < current_step_index ? "done" : "upcoming"
    end

    def step_marker(step_status)
      step_state(step_status) == "done" ? "✓" : (step_index(step_status) + 1).to_s
    end

    private

      def current_step_index
        @current_step_index ||= step_index(status)
      end

      def step_index(step_status)
        STEPS.index { |step| step[:status] == step_status } || STEPS.size
      end
  end
end
