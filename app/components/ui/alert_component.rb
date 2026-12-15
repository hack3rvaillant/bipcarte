module Ui
  # Bandeau d'alerte — équivalent du partial shared/ui/_alert (COM-47).
  class AlertComponent < ViewComponent::Base
    VARIANTS = {
      info: "bg-info-soft text-info border-info/30",
      success: "bg-success-soft text-success border-success/30",
      warning: "bg-warning-soft text-warning border-warning/30",
      danger: "bg-danger-soft text-danger border-danger/30"
    }.freeze
    ICONS = { info: "ℹ️", success: "✅", warning: "⚠️", danger: "⛔" }.freeze

    attr_reader :variant, :title, :message, :classes, :element_id

    def initialize(variant: :info, title: nil, message: nil, classes: nil, id: nil)
      @variant = variant.to_sym
      @title = title
      @message = message
      @classes = classes
      @element_id = id
    end

    def role
      %i[warning danger].include?(variant) ? "alert" : "status"
    end

    def variant_class
      VARIANTS.fetch(variant, VARIANTS[:info])
    end

    def icon
      ICONS.fetch(variant, "ℹ️")
    end
  end
end
