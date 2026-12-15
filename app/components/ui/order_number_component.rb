module Ui
  # Numéro de commande « numéro McDo » — équivalent du partial shared/ui/_order_number (COM-47).
  class OrderNumberComponent < ViewComponent::Base
    attr_reader :number, :label, :size, :dark, :announce

    def initialize(number: "042", label: I18n.t("bipcarte.ui.order_number.default_label"), size: :lg, dark: false, announce: true)
      @number = number
      @label = label
      @size = size.to_sym
      @dark = dark
      @announce = announce
    end

    def display_number
      raw = number.to_s
      raw.match?(/\A\d+\z/) ? raw.rjust(3, "0") : raw
    end

    def size_class
      size == :xl ? "text-display-xl" : "text-display"
    end

    def color_class
      dark ? "text-accent" : "text-primary-strong"
    end

    def label_class
      dark ? "text-night-ink-soft" : "text-ink-soft"
    end
  end
end
