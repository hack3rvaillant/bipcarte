module Ui
  # Prix TTC avec centimes, tabular-nums — équivalent du partial shared/ui/_price (COM-47).
  class PriceComponent < ViewComponent::Base
    SIZES = { sm: "text-sm", md: "text-md", lg: "text-lg", xl: "text-2xl" }.freeze

    attr_reader :amount, :size, :ttc, :classes

    def initialize(amount: 0, size: :md, ttc: false, classes: nil)
      @amount = amount
      @size = size.to_sym
      @ttc = ttc
      @classes = classes
    end

    def size_class
      SIZES.fetch(size, SIZES[:md])
    end

    def formatted
      helpers.number_to_currency(amount, unit: "€", format: "%n %u", separator: ",", delimiter: " ")
    end
  end
end
