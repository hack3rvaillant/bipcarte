module Ui
  # Champ mot de passe avec bouton « Afficher le mot de passe » (Stimulus
  # `password-visibility`, `aria-pressed` et `aria-controls`). Le champ reste
  # un Ui::InputComponent ; le bouton est une cible tactile ≥ 44 px.
  class PasswordInputComponent < ViewComponent::Base
    attr_reader :name, :label, :field_id, :required, :autocomplete, :autofocus, :hint, :error, :describedby,
                :show_label, :hide_label

    def initialize(name:, label:, id: nil, required: false, autocomplete: nil, autofocus: false,
                   hint: nil, error: nil, describedby: nil, show_label: nil, hide_label: nil)
      @name = name
      @label = label
      @field_id = id || name.to_s.tr("_", "-")
      @required = required
      @autocomplete = autocomplete
      @autofocus = autofocus
      @hint = hint
      @error = error
      @describedby = describedby
      @show_label = show_label
      @hide_label = hide_label
    end

    def show_label_text
      show_label || I18n.t("bipcarte.ui.password_visibility.show")
    end

    def hide_label_text
      hide_label || I18n.t("bipcarte.ui.password_visibility.hide")
    end

    def toggle_class
      "bip-focus mt-1 inline-flex min-h-11 items-center self-start rounded-sm border-0 bg-transparent p-0 text-sm " \
        "font-semibold text-primary-strong underline"
    end
  end
end
