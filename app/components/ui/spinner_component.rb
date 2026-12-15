module Ui
  # Indicateur de chargement — équivalent du partial shared/ui/_spinner (COM-47).
  class SpinnerComponent < ViewComponent::Base
    SIZES = { sm: "size-4", md: "size-6", lg: "size-10" }.freeze

    attr_reader :size, :label, :classes

    def initialize(size: :md, label: I18n.t("bipcarte.ui.spinner.label"), classes: nil)
      @size = size.to_sym
      @label = label
      @classes = classes
    end

    def size_class
      SIZES.fetch(size, SIZES[:md])
    end
  end
end
