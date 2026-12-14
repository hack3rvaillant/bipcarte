class MenuItem < ApplicationRecord
  # 14 allergènes INCO (règlement UE 1169/2011)
  ALLERGENS = %w[
    gluten crustaces oeufs poissons arachides soja lait fruits_a_coque
    celeri moutarde sesame sulfites lupin mollusques
  ].freeze

  LABELS = %w[vegan vegetarien sans_gluten halal].freeze
  STATIONS = %w[cuisine bar].freeze

  belongs_to :restaurant
  belongs_to :category
  has_many :option_groups, -> { order(:position, :id) }, dependent: :destroy
  has_many :order_items, dependent: :restrict_with_error

  validates :name, presence: true
  validates :price_cents, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :station, inclusion: { in: STATIONS }
  validates :kcal, numericality: { only_integer: true, greater_than_or_equal_to: 0 }, allow_nil: true
  validate :allergens_within_inco
  validate :labels_within_allowed

  scope :available, -> { where(available: true) }
  scope :ordered, -> { order(:position, :id) }

  def price_euros
    format("%.2f", price_cents / 100.0)
  end

  private

  def allergens_within_inco
    invalid = Array(allergens) - ALLERGENS
    errors.add(:allergens, "codes INCO inconnus : #{invalid.join(', ')}") if invalid.any?
  end

  def labels_within_allowed
    invalid = Array(labels) - LABELS
    errors.add(:labels, "labels inconnus : #{invalid.join(', ')}") if invalid.any?
  end
end
