module Ui
  # Bottom sheet mobile-first (<dialog> natif) — équivalent du partial shared/ui/_bottom_sheet (COM-47).
  class BottomSheetComponent < ViewComponent::Base
    TITLE_TAGS = %i[h2 h3 h4].freeze

    attr_reader :sheet_id, :title, :subtitle, :open, :inline, :title_tag, :classes, :data, :aria

    def initialize(id: "bottom-sheet", title: nil, subtitle: nil, open: false, inline: false,
                   title_tag: :h2, classes: nil, data: {}, aria: {})
      @sheet_id = id
      @title = title
      @subtitle = subtitle
      @open = open
      @inline = inline
      @title_tag = TITLE_TAGS.include?(title_tag.to_sym) ? title_tag.to_sym : :h2
      @classes = classes
      @data = data
      @aria = aria
    end

    def position_class
      inline ? "bottom-sheet--inline" : "fixed inset-x-0 bottom-0 m-auto"
    end
  end
end
