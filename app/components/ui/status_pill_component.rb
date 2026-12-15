module Ui
  # Pastille de statut de commande — équivalent du partial shared/ui/_status_pill (COM-47).
  # Toujours couleur + libellé texte (AA).
  class StatusPillComponent < ViewComponent::Base
    LABELS = {
      received: "Reçue",
      preparing: "En préparation",
      ready: "Prête",
      served: "Servie"
    }.freeze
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
      LABELS.fetch(status, status.to_s)
    end

    def tone
      TONES.fetch(status, :neutral)
    end
  end
end
