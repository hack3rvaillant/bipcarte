module Ui
  # Carte de contenu — équivalent du partial shared/ui/_card (COM-47).
  class CardComponent < ViewComponent::Base
    PADDINGS = { sm: "p-3", md: "p-4", lg: "p-6" }.freeze

    attr_reader :title, :subtitle, :padding, :classes

    def initialize(title: nil, subtitle: nil, padding: :md, classes: nil)
      @title = title
      @subtitle = subtitle
      @padding = padding.to_sym
      @classes = classes
    end

    def padding_class
      PADDINGS.fetch(padding, PADDINGS[:md])
    end
  end
end
