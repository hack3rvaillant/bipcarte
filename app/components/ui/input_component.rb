module Ui
  # Champ texte — équivalent du partial shared/ui/_input (COM-47).
  # Label visible, 16 px (pas de zoom iOS), cible >= 44 px, erreur lue par lecteur d'écran.
  class InputComponent < ViewComponent::Base
    attr_reader :name, :label, :field_id, :type, :value, :placeholder, :hint, :error,
                :required, :disabled, :autocomplete, :inputmode, :maxlength, :min, :max,
                :classes, :data, :autofocus, :describedby

    def initialize(name: "", label: nil, id: nil, type: "text", value: nil, placeholder: nil,
                   hint: nil, error: nil, required: false, disabled: false, autocomplete: nil,
                   inputmode: nil, maxlength: nil, min: nil, max: nil, classes: nil, data: {},
                   autofocus: false, describedby: nil)
      @name = name
      @label = label
      @field_id = id || name.to_s.tr("_", "-")
      @type = type
      @value = value
      @placeholder = placeholder
      @hint = hint
      @error = error
      @required = required
      @disabled = disabled
      @autocomplete = autocomplete
      @inputmode = inputmode
      @maxlength = maxlength
      @min = min
      @max = max
      @classes = classes
      @data = data
      @autofocus = autofocus
      @describedby = describedby
    end

    def hint_id
      hint.present? ? "#{field_id}-hint" : nil
    end

    def error_id
      error.present? ? "#{field_id}-error" : nil
    end

    def described_by
      [ hint_id, error_id, describedby ].compact.join(" ").presence
    end

    def input_class
      [
        "bip-focus block w-full min-h-11 rounded-md border bg-bg px-3 py-2 text-md text-ink placeholder:text-ink-soft",
        error.present? ? "border-danger" : "border-border",
        (disabled ? "opacity-60 cursor-not-allowed bg-surface" : ""),
        classes
      ].reject(&:blank?).join(" ")
    end
  end
end
