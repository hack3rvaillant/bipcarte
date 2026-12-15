module Ui
  # Tableau simple (listes admin) — équivalent du partial shared/ui/_table (COM-47).
  class TableComponent < ViewComponent::Base
    attr_reader :headers, :rows, :caption, :empty_title, :empty_text, :classes

    def initialize(headers: [], rows: [], caption: nil, empty_title: I18n.t("bipcarte.ui.table.empty_title"),
                   empty_text: nil, classes: nil)
      @headers = headers
      @rows = rows
      @caption = caption
      @empty_title = empty_title
      @empty_text = empty_text
      @classes = classes
    end
  end
end
