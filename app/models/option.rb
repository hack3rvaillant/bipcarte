class Option < ApplicationRecord
  belongs_to :group, class_name: "OptionGroup", foreign_key: :group_id

  validates :name, presence: true
  validates :price_delta_cents, numericality: { only_integer: true }

  scope :ordered, -> { order(:position, :id) }
end
