module Ui
  # Contrôle segmenté (onglets) — équivalent du partial shared/ui/_tabs (COM-47).
  class TabsComponent < ViewComponent::Base
    attr_reader :items, :label, :size

    def initialize(items: [], label: I18n.t("bipcarte.ui.tabs.default_label"), size: :md)
      @items = items
      @label = label
      @size = size.to_sym
    end

    def pad_class
      size == :sm ? "px-3 text-sm" : "px-4 text-md"
    end

    def item_label(item)
      item.is_a?(Hash) ? (item[:label] || item["label"]) : item[0]
    end

    def item_href(item)
      item.is_a?(Hash) ? (item[:href] || item["href"]) : item[1]
    end

    def item_active?(item)
      item.is_a?(Hash) ? (item[:active] || item["active"]) : false
    end

    def item_class(item)
      [
        "bip-focus inline-flex min-h-11 items-center justify-center rounded-sm font-semibold no-underline transition-colors",
        pad_class,
        (item_active?(item) ? "bg-bg text-primary-strong shadow-card" : "text-ink-soft hover:text-ink")
      ].join(" ")
    end
  end
end
