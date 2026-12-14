module Ui
  # Bottom sheet mobile-first (<dialog> natif) — équivalent du partial shared/ui/_bottom_sheet (COM-47).
  class BottomSheetComponent < ViewComponent::Base
    attr_reader :sheet_id, :title, :subtitle, :open, :inline, :classes

    def initialize(id: "bottom-sheet", title: nil, subtitle: nil, open: false, inline: false,
                   classes: nil)
      @sheet_id = id
      @title = title
      @subtitle = subtitle
      @open = open
      @inline = inline
      @classes = classes
    end

    def position_class
      inline ? "bottom-sheet--inline" : "fixed inset-x-0 bottom-0 m-auto"
    end
  end
end
