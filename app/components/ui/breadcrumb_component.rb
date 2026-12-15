module Ui
  # Fil d'Ariane du design system Bipcarte : liste ordonnée de maillons.
  # Le dernier maillon est la page courante (aria-current="page").
  class BreadcrumbComponent < ViewComponent::Base
    Item = Struct.new(:label, :href, keyword_init: true)

    attr_reader :items, :label

    def initialize(items:, label: nil)
      @items = items.map { |item| item.is_a?(Hash) ? Item.new(**item.symbolize_keys) : item }
      @label = label
    end

    def last?(index)
      index == items.length - 1
    end
  end
end
