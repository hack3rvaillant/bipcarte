# Réordonnancement par échange de `position` au sein d'un scope de fratrie
# (catégories d'un restaurant, plats d'une catégorie). Testable sans JS :
# chaque appel échange la ligne avec sa voisine immédiate.
module Reorderable
  extend ActiveSupport::Concern

  def move_up!
    reorder_within_siblings(-1)
  end

  def move_down!
    reorder_within_siblings(1)
  end

  private

    # Le modèle incluant définit `reorder_siblings` (relation ordonnée des frères).
    def reorder_within_siblings(offset)
      ids = reorder_siblings.order(:position, :id).pluck(:id)
      index = ids.index(id)
      target = index ? index + offset : -1
      return false if index.nil? || target.negative? || target >= ids.size

      ids[index], ids[target] = ids[target], ids[index]
      transaction do
        ids.each_with_index do |sibling_id, position|
          self.class.where(id: sibling_id).update_all(position: position)
        end
      end
      true
    end
end
