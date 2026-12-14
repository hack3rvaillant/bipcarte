class Category < ApplicationRecord
  belongs_to :restaurant
  has_many :menu_items, -> { order(:position, :id) }, dependent: :restrict_with_error

  validates :name, presence: { message: "Le nom est obligatoire" },
                   uniqueness: { scope: :restaurant_id, message: "Ce nom est déjà utilisé" }
  validates :position, numericality: { only_integer: true, greater_than_or_equal_to: 0 }

  scope :ordered, -> { order(:position, :id) }

  def move_up!
    reorder_within_restaurant(-1)
  end

  def move_down!
    reorder_within_restaurant(1)
  end

  private

  def reorder_within_restaurant(offset)
    ids = restaurant.categories.order(:position, :id).pluck(:id)
    index = ids.index(id)
    target = index ? index + offset : -1
    return false if index.nil? || target.negative? || target >= ids.size

    ids[index], ids[target] = ids[target], ids[index]
    transaction do
      ids.each_with_index { |sibling_id, position| Category.where(id: sibling_id).update_all(position: position) }
    end
    true
  end
end
