module Ui
  # Liste déroulante — équivalent du partial shared/ui/_select (COM-47).
  class SelectComponent < ViewComponent::Base
    attr_reader :name, :label, :options, :field_id, :selected, :include_blank, :hint, :error,
                :required, :disabled, :classes

    def initialize(name: "", label: nil, options: [], id: nil, selected: nil, include_blank: nil,
                   hint: nil, error: nil, required: false, disabled: false, classes: nil)
      @name = name
      @label = label
      @options = options
      @field_id = id || name.to_s.tr("_", "-")
      @selected = selected
      @include_blank = include_blank
      @hint = hint
      @error = error
      @required = required
      @disabled = disabled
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

    def select_class
      [
        "bip-focus block w-full min-h-11 rounded-md border bg-bg px-3 py-2 text-md text-ink",
        error.present? ? "border-danger" : "border-border",
        (disabled ? "opacity-60 cursor-not-allowed bg-surface" : ""),
        classes
      ].reject(&:blank?).join(" ")
    end

    def option_selected?(option_value)
      selected.to_s == option_value.to_s
    end
  end
end
