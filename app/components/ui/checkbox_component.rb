module Ui
  # Case à cocher — équivalent du partial shared/ui/_checkbox (COM-47).
  class CheckboxComponent < ViewComponent::Base
    attr_reader :name, :label, :field_id, :value, :checked, :hint, :error, :disabled,
                :required, :classes

    def initialize(name: "", label: nil, id: nil, value: "1", checked: false, hint: nil,
                   error: nil, disabled: false, required: false, classes: nil)
      @name = name
      @label = label
      @field_id = id || name.to_s.tr("_", "-")
      @value = value
      @checked = checked
      @hint = hint
      @error = error
      @disabled = disabled
      @required = required
      @classes = classes
    end

    def hint_id
      hint.present? ? "#{field_id}-hint" : nil
    end

    def error_id
      error.present? ? "#{field_id}-error" : nil
    end

    def described_by
      [ hint_id, error_id ].compact.join(" ").presence
    end
  end
end
