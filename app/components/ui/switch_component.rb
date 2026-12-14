module Ui
  # Interrupteur (ex. « Épuisé » F28) — équivalent du partial shared/ui/_switch (COM-47).
  class SwitchComponent < ViewComponent::Base
    attr_reader :name, :label, :field_id, :checked, :hint, :disabled, :value, :classes

    def initialize(name: "", label: nil, id: nil, checked: false, hint: nil, disabled: false,
                   value: "1", classes: nil)
      @name = name
      @label = label
      @field_id = id || name.to_s.tr("_", "-")
      @checked = checked
      @hint = hint
      @disabled = disabled
      @value = value
      @classes = classes
    end

    def hint_id
      hint.present? ? "#{field_id}-hint" : nil
    end
  end
end
