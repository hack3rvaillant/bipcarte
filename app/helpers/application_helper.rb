module ApplicationHelper
  # Pastille de label côté carte client : les labels « verts » (Vegan, Végétarien, Sans gluten)
  # portent la variante succès .bip-tag--vegan ; les autres restent sur la pastille neutre .bip-tag.
  VEGAN_LABELS = [ "Vegan", "Végétarien", "Sans gluten" ].freeze

  def item_label_class(label)
    VEGAN_LABELS.include?(label) ? "bip-tag--vegan" : ""
  end
end
