module Ui
  # Barre supérieure d'écran — équivalent du partial shared/ui/_topbar (COM-47).
  class TopbarComponent < ViewComponent::Base
    attr_reader :title, :subtitle, :back_href, :back_label, :dark, :sticky, :right

    def initialize(title: "Bipcarte", subtitle: nil, back_href: nil, back_label: "Retour",
                   right: nil, dark: false, sticky: true)
      @title = title
      @subtitle = subtitle
      @back_href = back_href
      @back_label = back_label
      @right = right
      @dark = dark
      @sticky = sticky
    end

    def surface_class
      dark ? "bg-night-surface border-night-border text-night-ink" : "bg-bg border-border text-ink"
    end

    def soft_class
      dark ? "text-night-ink-soft" : "text-ink-soft"
    end

    def hover_bg_class
      dark ? "hover:bg-night-surface-2" : "hover:bg-surface"
    end
  end
end
