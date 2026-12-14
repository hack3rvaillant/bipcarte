module ApplicationHelper
  # Pastille de label côté carte client : les labels « verts » partagent la classe succès,
  # les autres gardent la pastille neutre.
  VEGAN_LABELS = [ "Vegan", "Végétarien", "Sans gluten" ].freeze

  def item_label_class(label)
    VEGAN_LABELS.include?(label) ? "bip-tag--vegan" : ""
  end
end
