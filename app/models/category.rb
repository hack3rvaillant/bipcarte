class Category < ApplicationRecord
  include Reorderable

  belongs_to :restaurant
  has_many :menu_items, -> { order(:position, :id) }, dependent: :restrict_with_error

  validates :name,
            presence: { message: ->(*) { I18n.t("bipcarte.models.category.name_required") } },
            uniqueness: { scope: :restaurant_id,
                          message: ->(*) { I18n.t("bipcarte.models.category.name_taken") } }
  validates :position, numericality: { only_integer: true, greater_than_or_equal_to: 0 }

  scope :ordered, -> { order(:position, :id) }

  private

  def reorder_siblings
    restaurant.categories
  end
end
