module Ui
  # Bouton du design system Bipcarte — équivalent du partial shared/ui/_button (COM-47).
  class ButtonComponent < ViewComponent::Base
    BASE = "bip-focus inline-flex items-center justify-center gap-2 rounded-md font-semibold leading-none transition-colors duration-150 select-none no-underline min-h-11 disabled:opacity-60 disabled:cursor-not-allowed aria-disabled:opacity-60 aria-disabled:cursor-not-allowed"
    SIZES = {
      sm: "px-3 text-sm",
      md: "px-4 text-md",
      lg: "min-h-13 px-6 text-lg",
      icon: "size-11 p-0 text-lg"
    }.freeze
    VARIANTS = {
      primary: "bg-primary text-white hover:bg-primary-strong active:bg-primary-strong",
      secondary: "bg-bg text-ink border border-border hover:bg-surface active:bg-surface-strong",
      ghost: "bg-transparent text-primary hover:bg-primary-soft active:bg-primary-soft",
      danger: "bg-danger text-white hover:brightness-90 active:brightness-90",
      danger_ghost: "bg-transparent text-danger border border-danger/40 hover:bg-danger-soft active:bg-danger-soft"
    }.freeze

    attr_reader :label, :variant, :size, :disabled, :loading, :href, :block, :type,
                :element_id, :data, :aria_label, :aria_controls, :form, :classes

    def initialize(label:, variant: :primary, size: :md, disabled: false, loading: false,
                   href: nil, block: false, type: "button", id: nil, data: {}, aria_label: nil,
                   aria_controls: nil, form: nil, classes: nil)
      @label = label
      @variant = variant.to_sym
      @size = size.to_sym
      @disabled = disabled
      @loading = loading
      @href = href
      @block = block
      @type = type
      @element_id = id
      @data = data
      @aria_label = aria_label
      @aria_controls = aria_controls
      @form = form
      @classes = classes
    end

    # Classes du bouton réutilisables hors composant (ex. `button_to` qui porte
    # son propre `<form>` et ne peut pas passer par `render`).
    # `nil` est toléré comme valeur par défaut (:primary / :md), comme le faisait
    # l'ancien partial `shared/ui/_button` (`locals.fetch(:size, :md)`).
    def self.button_classes(variant: :primary, size: :md, block: false, classes: nil)
      variant_key = (variant || :primary).to_sym
      size_key = (size || :md).to_sym
      [ BASE, SIZES.fetch(size_key, SIZES[:md]), VARIANTS.fetch(variant_key, VARIANTS[:primary]),
        (block ? "w-full" : ""), classes ].reject(&:blank?).join(" ")
    end

    def classes_list
      self.class.button_classes(variant: variant, size: size, block: block, classes: classes)
    end

    def loading_spinner?
      loading
    end

    def disabled_button?
      disabled || loading
    end
  end
end
