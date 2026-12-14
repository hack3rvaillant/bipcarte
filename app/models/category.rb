class Category < ApplicationRecord
  belongs_to :restaurant
  has_many :menu_items, dependent: :restrict_with_error

  validates :name, presence: true, uniqueness: { scope: :restaurant_id }
  validates :position, numericality: { only_integer: true, greater_than_or_equal_to: 0 }

  scope :ordered, -> { order(:position, :id) }
end
