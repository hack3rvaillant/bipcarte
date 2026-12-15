module Ui
  # Sélecteur de quantité — équivalent du partial shared/ui/_quantity_stepper (COM-47).
  class QuantityStepperComponent < ViewComponent::Base
    BTN_CLASS = "bip-focus inline-flex size-11 items-center justify-center rounded-md border border-border bg-bg text-xl font-bold text-ink hover:bg-surface active:bg-surface-strong disabled:opacity-50 disabled:cursor-not-allowed"

    attr_reader :name, :value, :min, :max, :label, :field_id, :disabled, :data,
                :decrement_action, :increment_action

    def initialize(name: "quantity", value: 1, min: 0, max: 99,
                   label: I18n.t("bipcarte.ui.quantity_stepper.default_label"),
                   id: nil, disabled: false, data: {}, decrement_action: nil, increment_action: nil)
      @name = name
      @value = value
      @min = min
      @max = max
      @label = label
      @field_id = id || name.to_s.tr("_", "-")
      @disabled = disabled
      @data = data
      @decrement_action = decrement_action
      @increment_action = increment_action
    end

    def decrement_disabled?
      disabled || value <= min
    end

    def increment_disabled?
      disabled || value >= max
    end

    def decrement_data
      data.merge(action: decrement_action)
    end

    def increment_data
      data.merge(action: increment_action)
    end
  end
end
