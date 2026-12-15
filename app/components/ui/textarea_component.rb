module Ui
  # Zone de texte — équivalent du partial shared/ui/_textarea (COM-47).
  class TextareaComponent < ViewComponent::Base
    attr_reader :name, :label, :field_id, :value, :hint, :error, :rows, :maxlength,
                :placeholder, :required, :disabled, :classes, :data

    def initialize(name: "", label: nil, id: nil, value: nil, hint: nil, error: nil,
                   rows: 3, maxlength: nil, placeholder: nil, required: false, disabled: false,
                   classes: nil, data: {})
      @name = name
      @label = label
      @field_id = id || name.to_s.tr("_", "-")
      @value = value.to_s
      @hint = hint
      @error = error
      @rows = rows
      @maxlength = maxlength
      @placeholder = placeholder
      @required = required
      @disabled = disabled
      @classes = classes
      @data = data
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

    def area_class
      [
        "bip-focus block w-full rounded-md border bg-bg px-3 py-2 text-md text-ink placeholder:text-ink-soft",
        error.present? ? "border-danger" : "border-border",
        (disabled ? "opacity-60 cursor-not-allowed bg-surface" : ""),
        classes
      ].reject(&:blank?).join(" ")
    end
  end
end
