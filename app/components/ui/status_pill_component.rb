module Ui
  # Pastille de statut de commande — équivalent du partial shared/ui/_status_pill (COM-47).
  # Toujours couleur + libellé texte (AA).
  class StatusPillComponent < ViewComponent::Base
    TONES = {
      received: :info,
      preparing: :warning,
      ready: :success,
      served: :neutral
    }.freeze

    attr_reader :status, :size

    def initialize(status: :received, size: :md)
      @status = status.to_sym
      @size = size.to_sym
    end

    def label
      I18n.t("bipcarte.orders.statuses.#{status}", default: status.to_s)
    end

    def tone
      TONES.fetch(status, :neutral)
    end
  end
end
